function prj_shutdown()
fprintf('[Project] 关闭\n');

    % 与 startup 里加过的路径严格对应
            % targets = { ...
            %     'E:\Ephys\code\LWQ\LWQ_myfun', ...
            %     'E:\Ephys\code\LWQ\eeglab-develop', ...
            %     genpath('E:\Ephys\code\LWQ\open-ephys-matlab-tools-v1300') ...
            % };
    targets = { ...
        'src\utils\LWQ_myfun', ...
        'src\utils\eeglab-develop', ...
        genpath('src\utils\open-ephys-matlab-tools-v1300') ...
    };
    for k = 1:numel(targets)
        dirs = strsplit(targets{k}, pathsep);
        for d = dirs
            p = char(d);
            if isempty(p), continue; end
            if any(strcmp(strsplit(path, pathsep), p))   % 精确判断
                rmpath(p);
            end
        end
    end

    disp('codepath removed! OK to close MATLAB');
end