openProject('E:\Ephys\code\LWQ\ephys_seizure_prj\ephys_seizure.prj');



        % % 可在此加载配置、检查依赖版本、设环境变量
        % % 示例：确保 src/tests 在路径上（双保险）
        % for d = ["src", "tests"]
        %     p = fullfile(proj.RootFolder, d);
        %     if isfolder(p) && ~contains(path, p)
        %         addPath(proj, p);
        %     end
        % end



%%
proj = currentProject;
% 1) 文件必须先真实存在
fid = fopen(fullfile(proj.RootFolder,'prj_startup.m'),'w');
fprintf(fid, '%s\n', ...
"function prj_startup()", ...
"fprintf('[Project] 启动\n');", ...
"end");
fclose(fid);

fid = fopen(fullfile(proj.RootFolder,'prj_shutdown.m'),'w');
fprintf(fid, '%s\n', ...
"function prj_shutdown()", ...
"fprintf('[Project] 关闭\n');", ...
"end");
fclose(fid);

% 2) 文件必须先加入项目（否则报 "not in the project"）
addFile(proj, fullfile(proj.RootFolder,'prj_startup.m'));
addFile(proj, fullfile(proj.RootFolder,'prj_shutdown.m'));

% 3) 再注册为启动/关闭脚本
addStartupFile(proj, fullfile(proj.RootFolder,'prj_startup.m'));
addShutdownFile(proj, fullfile(proj.RootFolder,'prj_shutdown.m'));



% 4) 验证
disp(proj.StartupFiles);
disp(proj.ShutdownFiles);

close(proj);   % save and close


%%
!git init

!git rev-parse --is-inside-work-tree


%%
cmd
taskkill /F /IM MATLAB.exe /T


%%





%%%%

%% setup_project.m —— 由项目负责人运行一次
% 项目根目录（建议放在 Git 仓库根目录）
projRoot = 'E:\Ephys\code\LWQ\ephys_seizure_prj';   % 按实际修改
projName = 'ephys_seizure';
projPath = fullfile(projRoot, [projName '.prj']);

if ~isfolder(projRoot), mkdir(projRoot); end

% 1) 新建项目（若已存在则打开）
if isfile(projPath)
    proj = openProject(projPath);
else
    proj = matlab.project.createProject('Name', projName, ...
                                        'Folder', projRoot);
end


%% 2) 目录结构
folders = ["src", "scripts", "data", "data/raw", "data/processed", ...
           "tests", "docs", "config"];
for f = folders
    p = fullfile(projRoot, f);
    if ~isfolder(p), mkdir(p); end
    addPath(proj, p);              % 加入项目路径
end

% 数据目录不纳入源码管理（见 .gitignore）




cd("E:\Ephys\code\LWQ\ephys_seizure_prj");

% 1) 创建空项目（不接源码管理）
proj = matlab.project.createProject("ephys_seizure");
root=pwd;
% 2) 添加源代码路径（含子文件夹）
addPath(proj, fullfile(root,"src"));
addPath(proj, fullfile(root,"tests"));

% 3) 测试目录：加入路径并标记为测试文件夹
addFile(proj, fullfile(pwd,"tests"));       % 让 Project 面板识别该文件夹
addFile(proj, fullfile(root,"startup.m"));
addFile(proj, fullfile(root,"shutdown.m"));
% 4) 注册启动/关闭脚本（需先创建这两个文件，见第 3 节）
addStartupFile(proj, fullfile(pwd,"startup.m"));
addShutdownFile(proj, fullfile(pwd,"shutdown.m"));

% 5) 保存
save(proj);