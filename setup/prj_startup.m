function prj_startup()
    fprintf('[Project] 启动...\n');

    % proj=correntProject;
    % if isempty(proj)
    %     warning('未检测到当前项目');
    %     return;
    % end
    % root = char(proj.RootFolder);
    root = fileparts(fileparts(mfilename('fullpath')));

    %% 1) 官方工具箱检查（只需检查，无需加载）
    req = ["Signal Processing Toolbox", ...
           "Statistics and Machine Learning Toolbox"];
    inst = {ver().Name};
    for t = req
        if ~any(strcmp(inst, t))
            warning('prj:missingToolbox', '缺少工具箱: %s', t);
        end
    end

    %% 1) 项目核心代码：src和src/core
srcPaths = { ...
    fullfile(root, 'src'), ...
    fullfile(root, 'src', 'core'), ...
    fullfile(root, 'src', 'core', 'ephys'), ...
    fullfile(root, 'src', 'core', 'ISE') ...
};
    for k = 1:numel(srcPaths)
        p = char(srcPaths{k});
        if ~isfolder(p)
            warning('prj:missingSrc', '源码路径不存在: %s', p);
            continue;
        end
        if ~any(strcmp(strsplit(path, pathsep), p))
            addpath(p);
        end
        fprintf('[Project] src: %s\n', p);
    end

    %% 2) 第三方工具包：src/utils下
    % thirdParty = { ...
    %     fullfile(root, 'src','utils','LWQ_myfun'),                        'end'; ...
    %     fullfile(root, 'src','utils','eeglab-develop'),                   'begin'; ...
    %     fullfile(root, 'src','utils','open-ephys-matlab-tools-v1300'),    'end' ...
    % };

    thirdParty = { ...
        fullfile(root, 'src','utils','LWQ_myfun'),            'end'; ...
        'E:\Ephys\code\LWQ\eeglab-develop',                   'begin'; ...
        'E:\Ephys\code\LWQ\TDTMatlabSDK\TDTSDK',              'begin'; ...
        'E:\Ephys\code\LWQ\open-ephys-matlab-tools-v1300',    'end' ...
    };
% thirdParty = struct( ...
%     'path', {"src\utils\LWQ_myfun", ...
%              "src\utils\eeglab-develop", ...
%              "src\utils\open-ephys-matlab-tools-v1300", ...
%              "src\core"}, ...
%     'mode', {"end", "begin", "end","end"});   % 3 个 path → 3 个 mode

    for k = 1:size(thirdParty,1)
        p    = char(thirdParty{k,1});
        mode = char(thirdParty{k,2});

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
        %fprintf('[Project] utils: %s (%s)\n', p, mode);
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