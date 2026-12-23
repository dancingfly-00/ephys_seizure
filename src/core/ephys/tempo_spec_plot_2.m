%% created by Liao Wenqing 2026-11-26 13:30
%% 绘制时频图；生成原始数据和时频图（关注0-500Hz）对比，每30min一张图；以及完整原始数据和时频图对比。
% ========================================================================================================
% || 需要Workspace已经存在d_eeg,EEG,dataPath,若不存在，双击ch*_d_eeg.mat，EEG_**.mat, parameter.mat 导入。  ||
% || 切换到当前实验日期目录，例如 E:\Ephys\2026-10-30_12-05-58                                              ||
% ========================================================================================================
%% 检查d_eeg, EEG是否存在
% addpath('E:\Ephys\code\LWQ\LWQ_myfun');
var_names = {'d_eeg','EEG','dataPath'};
for i = 1:length(var_names)
    vname = var_names{i};
    if ~exist(vname, 'var') || isempty(eval(vname))% 先检查变量是否存在，再判断是否为空（短路或保证安全）
        error('变量 %s 未声明或为空，请检查数据。', vname);
    end
end
disp('d_eeg, EEG, dataPath存在，继续执行result文件夹创建...');
folderName = "result" + string(datetime('now', 'Format', 'yyyyMMdd'));% 创建文件夹，若已存在则跳过并提示
cd(dataPath);
if ~exist(folderName, 'dir')
    mkdir(folderName);
    disp(['文件夹已创建: ' folderName]);
else
    disp(['文件夹已存在: ' folderName]);
end
result_folder = fullfile(dataPath,folderName);
if pwd ~= result_folder
    cd(result_folder);
end
disp('variable and route check done!');
%% 调用函数进行时频图、zoom-in图绘制
% 提示：生成的图像不能中途关闭，否则保存失败
my_tf_plot(d_eeg,EEG);% 绘制频谱图、时频图
keyboard;
% ------------------手动输入想要显示的时间点----------------------/////////////
time_points = [1000 2000 2938 4000 5046 5147 5442 5601 5901 6081 6490 6528]; % <<< 修改此处：具体时间点（5~10个，更多也可以）
%---------------------------------------------------------------/////////////
stim_begin=stim_intervals(:,1)';
my_zoom_plot(d_eeg,EEG,time_points,'stim_begin',stim_begin);% 绘制zoom-in子图
save('parameter.mat', 'time_points', '-append');