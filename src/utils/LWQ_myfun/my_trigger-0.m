function evt=my_trigger(EEG,data)

function EEG=my_trigger(EEG,data)


addpath('E:\Ephys\code\LWQ\LWQ_myfun');
addpath('E:\Ephys\code\LWQ\eeglab-develop','-begin');
rehash;
fprintf('eeglab:\n');
which eeglab -all


        %读取trigger_onset
        if isfield(data.epocs, 'PtC0') %如果存在MRI发送的trigger（PtC0不为空）
            tick_onset    = data.epocs.PtC0.onset(:);   
            tick_offset   = data.epocs.PtC0.offset(:); 
            % for i = 1:length(onset_t)
            %     EEG.event(i).type = 'trigger_onset';
            %     EEG.event(i).latency = onset_t(i)*fs;
            %     EEG.event(i).latency_sec = onset_t(i);
            % end
        else
            warning('TDT_data.epocs 中不存在字段 PtC0');
            % onset_t = [];
        end

n = numel(tick_onset);
assert(numel(tick_offset) == n, 'offset 长度与 data 长度不一致');
assert(n >= 1, '没有 trigger 数据');

tick_dur = tick_offset - tick_onset;
[tick_onset, sortIdx] = sort(tick_onset);
tick_dur   = tick_dur(sortIdx);

tol = 1e-3;                         % 浮点比较容差（秒）
type = zeros(n,1);
unique_durs = [];              % 已出现过的 duration（按首次出现顺序）

for i = 1:n
    matched = false;
    for k = 1:numel(unique_durs)
        if abs(tick_dur(i) - unique_durs(k)) < tol
            type(i) = k;                     % 命中已有 duration → 沿用该 type
            matched = true;
            break;
        end
    end
    if ~matched
        unique_durs(end+1) = tick_dur(i);    %#ok<AGROW> 新 duration → 新 type
        type(i) = numel(unique_durs);
    end
end

% --- 6. 写入 TXT 文件 ---
outFile = 'trigger_events.txt';
fid = fopen(outFile, 'w');
if fid == -1
    error('无法创建文件: %s', outFile);
end

fprintf(fid, 'type\tlatency\tduration\n');
for k = 1:n
    fprintf(fid, '%d\t%.6f\t%.6f\n', type(k), tick_onset(k), tick_dur(k));
end
fclose(fid);

fprintf('事件列表已保存: %s (共 %d 个 trigger, 共 %d 种 type)\n', ...
        outFile, n, numel(unique_durs));

%% trigger cycle 3

pattern = [ones(1,9), 2];          % 匹配模式：9 个 type1 + 1 个 type2
L = numel(pattern);                % = 10
cycle_type_id = max(type) + 1;     % 压缩后新事件的 type 编号（可自行改，如 99）

new_type  = zeros(0,1);
new_onset = zeros(0,1);
new_dur   = zeros(0,1);

n_cycles = 0;                      % 成功压缩的循环数
n_kept   = 0;                      % 未匹配而原样保留的事件数

i = 1;
while i <= n
    if i + L - 1 <= n && isequal(type(i:i+L-1)', pattern)
        % 命中一个完整循环 → 压缩
        new_type(end+1,1)  = cycle_type_id;                %#ok<AGROW>
        new_onset(end+1,1) = tick_onset(i);                %#ok<AGROW>
        new_dur(end+1,1)   = sum(tick_dur(i:i+L-1));       %#ok<AGROW>
        n_cycles = n_cycles + 1;
        i = i + L;
    else
        % 未命中 → 原样保留
        new_type(end+1,1)  = type(i);                      %#ok<AGROW>
        new_onset(end+1,1) = tick_onset(i);                %#ok<AGROW>
        new_dur(end+1,1)   = tick_dur(i);                  %#ok<AGROW>
        n_kept = n_kept + 1;
        i = i + 1;
    end
end

% --- 写出新 TXT ---
outFile = 'trigger_events_cycles.txt';
fid = fopen(outFile, 'w');
if fid == -1
    error('无法创建文件: %s', outFile);
end
fprintf(fid, 'type\tonset\tduration\n');
for k = 1:numel(new_type)
    fprintf(fid, '%d\t%.6f\t%.6f\n', new_type(k), new_onset(k), new_dur(k));
end
fclose(fid);

fprintf('压缩完成：识别 %d 个 cycle（每个 = 9×type1 + 1×type2），保留 %d 个未匹配事件\n', ...
        n_cycles, n_kept);
fprintf('新事件列表已保存: %s\n', outFile);

%%

%% add events to EEG data
        T = readtable('trigger_events.txt');

        lat_frames = round(T.latency  * EEG.srate);   % 秒 -> 采样点
        dur_frames = round(T.duration * EEG.srate);   % 若 duration 本身已是 0 或采样点，改为 T.duration

        nEvt = height(T);
        evt  = struct('type', cell(1,nEvt), 'latency', cell(1,nEvt), 'duration', cell(1,nEvt));

        for i = 1:nEvt
            % type 兼容字符串 / cellstr / 数值
            if iscell(T.type)
                evt(i).type = T.type{i};
            elseif isstring(T.type)
                evt(i).type = char(T.type(i));
            else
                evt(i).type = T.type(i);      % 数值型 trigger 码保持原样
            end
            evt(i).latency  = lat_frames(i);
            evt(i).duration = dur_frames(i);
        end

% EEG.event = evt;
% EEG = eeg_checkset(EEG, 'eventconsistency');



%%
                            % event_table = readtable('trigger_events_cycles.txt'); % 
                            % %-------------------------------------------------------///////////
                            % if isempty(event_table)
                            %     warning('no spike in txt file!');
                            % end
                            % %------------
                            % % trigger_events = find(strcmp({EEG.event.type}, 'trigger_onset'));% 找到所有类型为 'trigger_onset' 的事件索引
                            % % if ~isempty(trigger_events)
                            % %     EEG = pop_editeventvals(EEG, 'delete', trigger_events);% 根据索引删除trigger_onset
                            % % end
                            % % bad_events = find(strcmp({EEG.event.type}, 'spike'));% 找到所有类型为 'spike' 的事件索引
                            % % if ~isempty(bad_events)
                            % %     EEG = pop_editeventvals(EEG, 'delete', bad_events);% 如果已经存在spike，根据索引删除
                            % % end
                            % new_types = event_table.Var1;          % 如果不存在，加载
                            % new_latencies_sec = event_table.Var2;  %latency单位是s
                            % new_value = event_table.Var3;          %spk_value
                            % new_latencies_samples = round(new_latencies_sec * EEG.srate);%将秒转换为采样点索引
                            % % n_current_events = length(EEG.event);  % 获取当前事件总数
                            % for i = 1:length(new_latencies_samples)% 将新事件追加到 EEG.event 结构体末尾
                            %     EEG.event(i).type = new_types{i};
                            %     EEG.event(i).latency = new_latencies_samples(i);
                            %     EEG.event(i).latency_sec = new_latencies_sec(i);
                            %     EEG.event(i).value = new_value(i);
                            % end
% EEG = eeg_checkset(EEG, 'eventconsistency');% 检查并更新数据集，使改动生效
% [ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, CURRENTSET);
% eeglab redraw;
% EEG_suffix=[EEG.setname 'e'];
% save_EEG_name=['EEG_' EEG_suffix '.mat'];
% save(save_EEG_name,'EEG'); %保存EEG结构
% disp('spike events loaded!');
%tada

end