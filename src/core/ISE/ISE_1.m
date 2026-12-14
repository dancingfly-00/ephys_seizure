% code version: 2026-11-30
% 说明：
%   Ch1         sig
%   Ch2         sig-ref
%   Ch3         ref
%   Ch3_1       ref filtered
        % %% 0. setting environment
        % clc;clear all
        % addpath('E:\Ephys\code\LWQ\LWQ_myfun');
        % addpath('E:\Ephys\code\LWQ\eeglab-develop','-begin');
        % rehash;
        % fprintf('eeglab:\n');
        % which eeglab -all
        % disp('0. environment set finish!');
%% Importing Ca-ISE data into Matlab
% ==================================================================
% ||----@ 命令行----                                               ||
% || 输入并启动eeglab                                               ||
% ||----代码--------                                               ||
% || 运行该节代码                                                   ||
% ==================================================================
% ---------------------手动输入信息-------------------------------///////////
% dataPath = 'E:\ISE-Ca2+\20261113';     % <<< 修改此处：TDT数据路径
% cd(dataPath);
% ann_text='20261103 KA syst. + Ca-ISE';           % <<< 修改此处：实验简介，作为最终绘图标题

            % dt1=load('20261113-Ca2+.mat');
% dt2=load('20261113-Ca2+_2.mat');
% dt3=load('20261113-Ca2+_3.mat');
% dt4=load('20261113-Ca2+_4.mat');

%弹窗，按顺序选择当天的所有数据，按顺序命名为dt1，dt2……

[files, path] = uigetfile('*.mat', '可以选择1个或多个 .mat 文件', 'MultiSelect', 'on');
if isequal(files, 0), disp('取消'); return; end
if ischar(files), files = {files}; end
files = sort(files);

for i = 1:numel(files)
    fullPath = fullfile(path, files{i});
    dt = load(fullPath);
    assignin('base', sprintf('dt%d', i), dt);
    fprintf('dt%d ← %s\n', i, files{i});
end
disp('完成：dt1, dt2, ... 已加载到工作区');
raw_sig =  dt1.ISE_Ch1.values';     % <<< 修改此处：sig数据
raw_diff = dt1.ISE_Ch2.values';     % <<< 修改此处：sig-ref数据
raw_ref =  dt1.ISE_Ch3.values';     % <<< 修改此处：ref数据
% 如果是分段记录的多个，按下面格式导入
% raw_sig =  [dt1.V20261113_Ca2__Ch1.values' dt2.V20261113_Ca2__2_Ch1.values' dt3.V20261113_Ca2__3_Ch1.values' dt4.V20261113_Ca2__4_Ch1.values'];
% raw_diff = [dt1.V20261113_Ca2__Ch2.values' dt2.V20261113_Ca2__2_Ch2.values' dt3.V20261113_Ca2__3_Ch2.values' dt4.V20261113_Ca2__4_Ch2.values'];
% raw_ref =  [dt1.V20261113_Ca2__Ch3.values' dt2.V20261113_Ca2__2_Ch3.values' dt3.V20261113_Ca2__3_Ch3.values' dt4.V20261113_Ca2__4_Ch3.values'];

                    % 弹窗输入刺激时间
                    prompt = {'输入刺激/给药时间 (单位 s):'};
                    dlgtitle = '设置刺激时间';
                    dims = [1 35];
                    definput = {'3600'}; % 默认值
                    answer = inputdlg(prompt,dlgtitle,dims,definput);
                    if isempty(answer)
                        error('用户取消输入，脚本终止');
                    end
                    stimu_time = str2double(answer{1});
                    if isnan(stimu_time)
                        error('输入不是有效数字！');
                    end



%% ---- 弹窗输入刺激时间（1 个或多个）----
prompt   = {'输入刺激/给药时间 (单位 s，多个用逗号或空格分隔):'};
dlgtitle = '设置刺激时间';
dims     = [1 45];
definput = {'3600'};
answer   = inputdlg(prompt, dlgtitle, dims, definput);

if isempty(answer)
    error('用户取消输入，脚本终止');
end

% 解析多个数值：逗号、空格、分号、中文逗号/分号均可分隔
strInput = strtrim(answer{1});
parts    = regexp(strInput, '[,\s;，；]+', 'split');
parts    = parts(~cellfun(@isempty, parts));
stimu_time = str2double(parts);

if any(isnan(stimu_time))
    error('输入包含无效数字，请检查！输入为：%s', strInput);
end
stimu_time = sort(stimu_time(:)');   % 行向量并排序

fprintf('刺激时间：%s s\n', num2str(stimu_time));
%%



% 弹窗输入采样率
prompt = {'输入spike2软件采样率 (单位 Hz):'};
dlgtitle = '设置spike2采样率';
dims = [1 35];
definput = {'25000'}; % 默认值
answer = inputdlg(prompt,dlgtitle,dims,definput);
if isempty(answer)
    error('用户取消输入，脚本终止');
end
srate = str2double(answer{1});
if isnan(srate)
    error('输入不是有效数字！');
end

%---------------------------------------------------------------/////////////

L1 = numel(raw_sig); L2 = numel(raw_diff); L3 = numel(raw_ref);
N = min([L1, L2, L3]);
raw_sig = raw_sig(1:N);
raw_diff = raw_diff(1:N);
raw_ref = raw_ref(1:N);
%去DC shift
%raw_sig=raw_sig-median(raw_sig); raw_diff=raw_diff-median(raw_diff); raw_ref=raw_ref-median(raw_ref);


%
% import to EEGLAB
% 第1、2、3行      sig，diff和ref。
% 第4、5、6行      去漂移的sig, diff和ref。
% 第7行            ref, 1-300Hz (常规癫痫ephys预处理滤波)

EEG = pop_importdata('dataformat', 'array', ...
                     'data', [raw_sig; raw_diff; raw_ref; raw_sig; raw_diff; raw_ref; raw_ref], ...
                     'srate', srate, ...
                     'chanlocs', []);               
[ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, 0);      
eeglab redraw;

labels = {'Sig','Sig-Ref','Ref','Sig_low','Sig-Ref_low','Ref_low','Ref_high'};
[EEG.chanlocs(1:EEG.nbchan).labels] = deal(labels{:});

% resample
sfx=2000;
EEG = pop_resample(EEG,sfx); % resampling to reduce computational burden, 25k --> 2k
EEG.setname='r';
EEG = eeg_checkset(EEG);
eeglab redraw;

%去高频毛刺：
sig_d  = double(EEG.data(1,:));
diff_d = double(EEG.data(2,:));
ref_d  = double(EEG.data(3,:));

EEG.data(4,:) = sgolayfilt(sig_d, 3,1001); % 试过161，200，250，2000，阶数2
EEG.data(5,:) = sgolayfilt(diff_d,3,1001);
EEG.data(6,:) = sgolayfilt(ref_d, 3,1001);
%第7行显示Ref常规ephys滤波
EEG_temp = pop_select(EEG, 'channel', 3);
EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',1);
EEG_temp = pop_eegfiltnew(EEG_temp, 'hicutoff',300);
EEG.data(7,:)=EEG_temp.data;
EEG.setname='rf';
EEG = eeg_checkset(EEG);
eeglab redraw;

%%
%根据基线去线性漂移
% y:原始信号，fs采样率，pre_idx给药前下标
% d_ch4=EEG.data(4,:);
% d_ch5=EEG.data(5,:);
% d_ch6=EEG.data(6,:);
temp_data=[EEG.data(4,:);EEG.data(5,:);EEG.data(6,:);];

pre_idx = 1:stimu_time*sfx;   % 基线时间段
    fprintf('基线点数：%d\n', length(pre_idx));
    if length(pre_idx) < 2
        error('基线区间点数不足！放大pre_win_s');
    end
t = (0:length(temp_data)-1)/sfx;
for i=1:size(temp_data,1)
    d_current=temp_data(i,:);
    p = polyfit(t(pre_idx), d_current(pre_idx),1);
    drift_line = polyval(p, t);
    d_current = d_current - drift_line;
    temp_data(i,:)=d_current;
end
EEG.data(4:6,:)=temp_data;
EEG = eeg_checkset(EEG);
eeglab redraw;
%save('EEG_detrend.mat','EEG');
%%
%为了显示方便，提取处理后的通道
EEG = pop_select(EEG, 'channel', [4 5 6 7]);
labels = {'Sig','Sig-Ref','Ref_low','Ref_high'};
[EEG.chanlocs(1:EEG.nbchan).labels] = deal(labels{:});
EEG = eeg_checkset(EEG);eeglab redraw;

%%
%为了显示方便，提取处理后的通道
EEG = pop_select(EEG, 'channel', [2 4]);
labels = {'Sig-Ref','Ref_high'};
[EEG.chanlocs(1:EEG.nbchan).labels] = deal(labels{:});
EEG = eeg_checkset(EEG);eeglab redraw;
%% save
save('EEG_4ch.mat','EEG');
%% seizure 绘制频率分布图
seizure_ch=4;
d_plot=EEG.data(seizure_ch,:);
my_tf_plot(d_plot,EEG);

%% seizure 绘制zoom-in子图
% 提示：生成的图像不能中途关闭，否则保存失败
% ------------------手动输入想要显示的时间点----------------------/////////////
time_points = [1000 1200 3600 3659 3810 6000 6360 7860]; % <<< 修改此处：具体时间点（5~10个，更多也可以）
%---------------------------------------------------------------/////////////
my_zoom_plot(d_plot,EEG,time_points);


% 加去DC shift
% 加去低频漂移
% 加代码：坐标换算。Ca/Ca_abseline