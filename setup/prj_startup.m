function prj_startup()
    fprintf('[Project] 启动...\n');
    %% 1) 官方工具箱检查（只需检查，无需加载）
    req = ["Signal Processing Toolbox", ...
           "Statistics and Machine Learning Toolbox"];
    inst = {ver().Name};
    for t = req
        if ~any(strcmp(inst, t))
            warning('prj:missingToolbox', '缺少工具箱: %s', t);
        end
    end

    %% 2) 第三方工具包路径加载
        % thirdParty = struct( ...
        %     'path', {"E:\Ephys\code\LWQ\LWQ_myfun", ...
        %              "E:\Ephys\code\LWQ\eeglab-develop", ...
        %              "E:\Ephys\code\LWQ\open-ephys-matlab-tools-v1300"}, ...
        %     'mode', {"end", "begin", "end"});   % 3 个 path → 3 个 mode
thirdParty = struct( ...
    'path', {"src\utils\LWQ_myfun", ...
             "src\utils\eeglab-develop", ...
             "src\utils\open-ephys-matlab-tools-v1300"}, ...
    'mode', {"end", "begin", "end"});   % 3 个 path → 3 个 mode
    % for k = 1:numel(thirdParty)
    %     p = char(thirdParty(k).path);
    %     if ~isfolder(p)
    %         warning('prj:missingPath', '路径不存在: %s', p);
    %         continue;
    %     end
    %     % 先移除再按指定位置加，保证顺序
    %     if contains(path, p)
    %         rmpath(p);
    %     end
    %     addpath(char(p), char("-" + thirdParty(k).mode));
    %     %addpath('E:\Ephys\code\LWQ\eeglab-develop','-begin');
    % end

    for k = 1:numel(thirdParty)
    p    = char(thirdParty(k).path);
    mode = char(thirdParty(k).mode);

    if ~isfolder(p)
        warning('prj:missingPath', '路径不存在: %s', p);
        continue;
    end

    % 精确判断是否已在 path 中
    if any(strcmp(strsplit(path, pathsep), p))
        rmpath(p);        % 只有真在才移除，不再警告
    end

    switch mode
        case 'begin'
            addpath(p, '-begin');   % 置顶
        otherwise
            addpath(p);             % 末尾（不传 flag 最兼容）
    end
    end

    %% 3) 校验关键函数可见
    hit = which('eeglab');
    if isempty(hit)
        warning('prj:missingEeglab', 'eeglab 未找到，检查路径');
    else
        fprintf('[Project] eeglab: %s\n', hit);
    end

    % %% 4) 统一随机种子（可选）
    % rng(0);

    fprintf('[Project] 0. environment set finish!\n');
end