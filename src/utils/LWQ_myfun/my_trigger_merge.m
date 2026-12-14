function EEG = my_trigger_merge(EEG, data, varargin)
% MY_TRIGGER 从 TDT 数据提取 MRI trigger，分类并写回 EEG.event
%
% 用法：
%   EEG = my_trigger_merge(EEG, data)
%   EEG = my_trigger_merge(EEG, data, 'Pattern', [1 1 1 1 1 1 1 1 1 2], ...
%                    'WriteTxt', true)
%
% 参数（Name-Value，均可选）：
%   'Pattern'    : 一个 cycle 的 type 序列，默认自动推断；给 [] 关闭压缩
%   'DurTol'     : duration 归类容差（秒），默认 1e-3
%   'WriteTxt'   : 是否导出 txt，默认 false（仅调试用）
%   'AddPath'    : 是否 addpath 硬编码目录，默认 false
%   'EventField' : 写回 EEG.event 的 trigger 来源，'slice'|'cycle'，默认 'slice'
%   Pattern - 字符串，取值:
%             'per slice*phase' | 'per phase' | 'per volume'
%         原样返回（函数提前结束）； ype(1:10);    type (1:1200)
%
% 输出：
%   EEG.event 追加 trigger 事件（type/latency/duration），并 eeg_checkset

    %% ---------- 0. 参数解析 ----------
    p = inputParser;
    addParameter(p, 'Pattern',    'per slice*phase');      % 空 = 自动推断
    addParameter(p, 'DurTol',     1e-3);
    addParameter(p, 'WriteTxt',   false);
    addParameter(p, 'AddPath',    false);
    addParameter(p, 'EventField', 'cycle');
    parse(p, varargin{:});
    opt = p.Results;

    if opt.AddPath
        addpath('E:\Ephys\code\LWQ\LWQ_myfun');
        addpath('E:\Ephys\code\LWQ\eeglab-develop', '-begin');
        rehash;
    end

    % ---- 入口判断 ----
    Pattern=opt.Pattern;
    switch lower(strtrim(Pattern))
        case 'per slice*phase'
            disp('remove trigger artifact per slice*phase: do not merge..return...');
            % 不运行该函数，直接返回
            return;
        case 'per phase'
            % 继续
        case 'per volume'
            % 继续
        otherwise
            error('getPattern:invalidInput', ...
                'Pattern 必须为 "per slice*phase" / "per phase" / "per volume"，当前: %s', Pattern);
    end
    %% ---------- 1. 读 trigger onset/offset ----------
    if ~isfield(data, 'epocs') || ~isfield(data.epocs, 'PtC0')
        warning('my_trigger:noPtC0', 'data.epocs.PtC0 不存在，跳过 trigger 处理');
        return;
    end
    tick_onset  = data.epocs.PtC0.onset(:);
    tick_offset = data.epocs.PtC0.offset(:);

    n = numel(tick_onset);
    if n == 0
        warning('my_trigger:empty', 'PtC0 无 trigger，跳过');
        return;
    end
    if numel(tick_offset) ~= n
        warning('my_trigger:lenMismatch', ...
            'onset(%d) 与 offset(%d) 长度不一致，按较短截断', n, numel(tick_offset));
        m = min(n, numel(tick_offset));
        tick_onset = tick_onset(1:m); tick_offset = tick_offset(1:m); n = m;
    end

    % 排序（用 sort 同时排 duration，避免二次索引错位）
    tick_dur = tick_offset - tick_onset;
    [tick_onset, sortIdx] = sort(tick_onset);
    tick_dur = tick_dur(sortIdx);

    %% ---------- 2. 按 duration 分类 type（稳健聚类） ----------
    % uniquetol 直接给出每个 duration 的类编号，O(n log n)，容差可配
    [~, ~, type] = uniquetol(tick_dur, opt.DurTol, 'DataScale', 1);
    % uniquetol 的第三输出是每个元素的类索引（从 1 开始），即 type
    type = type(:);
    org_type=tabulate(type);
    fprintf('[my_trigger] 共 %d 个 trigger，%d 种 duration type\n', ...
        n, numel(unique(type)));
    fprintf('[my_trigger] type 序列前 20: %s\n', mat2str(type(1:min(20,n))'));

    %% ---------- 3. 自动推断 cycle pattern（若未指定） ----------

    % ---- 根据 Pattern 重赋值 ----
    switch lower(strtrim(Pattern))
        case 'per phase'
            pattern = type(1:10)';
            disp('merge per phase, 1-10');
        case 'per volume'
            pattern = type(1:1200)';
            disp('merge per volume, 1-1200');
    end
    
    % if isempty(pattern)
    %     pattern = infer_cycle_pattern(type);
    %     if isempty(pattern)
    %         warning('my_trigger:noPattern', ...
    %             '未能自动推断 cycle pattern，跳过压缩（仅保留逐 trigger）');
    %     else
    %         fprintf('[my_trigger] 自动推断 pattern = %s\n', mat2str(pattern));
    %     end
    % end

    %% ---------- 4. 压缩 cycle（可选） ----------
    evt_src = struct('type', {}, 'onset', {}, 'dur', {});
    if ~isempty(pattern)
        [cyc_type, cyc_onset, cyc_dur, nCyc, nKept] = compress_cycles( ...
            type, tick_onset, tick_dur, pattern);
        evt_src = struct('type', num2cell(cyc_type), ...
                         'onset', num2cell(cyc_onset), ...
                         'dur',   num2cell(cyc_dur));
        fprintf('[my_trigger] 压缩：%d 个 cycle，保留 %d 个未匹配\n', nCyc, nKept);
    end

    % 逐 trigger 事件（总是构造，供 EventField='slice'）
    slice_evt = struct('type', num2cell(type), ...
                       'onset', num2cell(tick_onset), ...
                       'dur',   num2cell(tick_dur));

    %% ---------- 5. 选择写回哪套事件 ----------
    switch lower(opt.EventField)
        case 'slice', evt_src = slice_evt;
        case 'cycle'
            if isempty(evt_src)
                warning('my_trigger:noCycle', '无 cycle 事件，回退到 slice');
                evt_src = slice_evt;
            end
        otherwise
            error('my_trigger:badField', 'EventField 只能是 slice 或 cycle');
    end

    %% ---------- 6. 写回 EEG.event（真正生效） ----------
    fs = EEG.srate;
    nEvt = numel(evt_src);
    % EEG.event = struct('type', cell(1, nEvt), ...
    %                    'latency', cell(1, nEvt), ...
    %                    'duration', cell(1, nEvt));

    allTypes = [evt_src.type];      % 拼成数值数组（type 为数值）
                    % [modeType, modeCount] = mode(allTypes);
                    % fprintf('最多的 type = %d，出现 %d 次\n', modeType, modeCount);
add_type = allTypes(~ismember(allTypes, org_type));
%-------
if isempty(add_type)
    error('排除后数组为空，没有可选元素');
end
[modeType, modeCount] = mode(add_type);
%------

mask = ([evt_src.type] == modeType);     % 命中的索引
idxHit = find(mask);
nHit = numel(idxHit);


    EEG.event = struct('type', cell(1,nHit), 'latency', cell(1,nHit), 'duration', cell(1,nHit));
for k = 1:nHit
    i = idxHit(k);
    EEG.event(k).type     = 'trigger_merge';
    EEG.event(k).latency  = round(evt_src(i).onset * fs);
    EEG.event(k).duration = round(evt_src(i).dur   * fs);
end
EEG = eeg_checkset(EEG, 'eventconsistency');
% EEG = eeg_checkset(EEG);
% eeglab redraw;
fprintf('[my_trigger] 已写回 %d 个 trigger_merge 事件\n', nHit);

    %% ---------- 7. 可选导出 txt（调试） ----------
    if opt.WriteTxt
        export_events_txt(slice_evt, 'trigger_events.txt',        'latency');
        if ~isempty(evt_src) && strcmpi(opt.EventField, 'cycle')
            export_events_txt(evt_src, 'trigger_events_cycles.txt', 'onset');
        end
    end
end

%% ===================== 子函数 =====================

function pattern = infer_cycle_pattern(type)
% 从 type 序列自动推断最小重复周期（如 [1×9,2]）
    pattern = [];
    type = type(:)';                         % 统一成行向量（关键）
    n = numel(type);
    for L = 2:min(20, floor(n/2))
        p = type(1:L);                       % 行向量，不要转置
        if isequal(type(1:L), p) && isequal(type(1:2*L), [p, p])
            pattern = p;
            return;
        end
    end
end

function [cyc_type, cyc_onset, cyc_dur, nCyc, nKept] = compress_cycles( ...
        type, onset, dur, pattern)
% 把连续匹配 pattern 的段压缩成一个 cycle 事件，未匹配原样保留
    L = numel(pattern);
    n = numel(type);
    cyc_type = zeros(0,1); cyc_onset = zeros(0,1); cyc_dur = zeros(0,1);
    nCyc = 0; nKept = 0;
    i = 1;
    while i <= n
        if i + L - 1 <= n && isequal(type(i:i+L-1)', pattern)%符合pattern
            cyc_type(end+1,1)  = max(type) + 1;      %#ok<AGROW>
            cyc_onset(end+1,1) = onset(i);           %#ok<AGROW>
            cyc_dur(end+1,1)   = sum(dur(i:i+L-1));  %#ok<AGROW>
            nCyc = nCyc + 1;
            i = i + L;
        else
            cyc_type(end+1,1)  = type(i);            %#ok<AGROW>
            cyc_onset(end+1,1) = onset(i);           %#ok<AGROW>
            cyc_dur(end+1,1)   = dur(i);             %#ok<AGROW>
            nKept = nKept + 1;
            i = i + 1;
        end
    end
end

function export_events_txt(evt, fname, onsetField)
% 导出事件 txt（type, onset/latency, duration）
    fid = fopen(fname, 'w');
    if fid == -1, error('无法创建 %s', fname); end
    fprintf(fid, 'type\t%s\tduration\n', onsetField);
    for k = 1:numel(evt)
        fprintf(fid, '%d\t%.6f\t%.6f\n', evt(k).type, evt(k).onset, evt(k).dur);
    end
    fclose(fid);
    fprintf('[my_trigger] 已导出 %s（%d 个）\n', fname, numel(evt));
end