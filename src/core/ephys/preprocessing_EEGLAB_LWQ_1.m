%% modified by Liao Wenqing 2026-12-01 13:30
% naming annotation:
%    r  resample
%    c  channel selection
%    t  trigger artifact removal
%    n  notch
%    d  denoise
%    e  event
%    a  artifact removed
%-------------------------------------------
% pipeline:
% 0. go to directory of your data
% 1. import;
%    TDT        --> 1.1 "TDT import"
%    open ephys --> 1.2 "open ephys import"
% 2. resample (r)
% 3. select channel and time span (c)
% 4. denoise
%    TDT MRI    --> 4.1 (t)
%    notch      --> 4.2 (n)
%    denoise    --> 4.3 (d)
% 5. mark event (e)
% 6. artifact removal (a)
% 7. save data and parameters
%------------------------------------------
%% commonly used EEGLAB command
%  EEGlab界面，file --> load existing dataset --> 选中保存的EEG.mat
%  绘制某通道的数据
%  eegplot(EEG.data(ch, :), 'srate', EEG.srate, 'winlength', 1 ,'events',EEG.event); 
%  命令行打开scroll界面
%  eegplot(EEG.data, 'srate', EEG.srate, 'title', 'After HPF');%scroll图
%  保存为新的数据集
%  pop_saveset(EEG, 'filename', 'my_selected_data.set', 'filepath', '保存路径');
%  [ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, 0);  
%  EEG = eeg_checkset(EEG);
%  eeglab redraw;           % refresh EEGLAB state
        % %% 0. setting environment
        % clc;clear all
        % % add LWQ/eeglab-develop to path
        % addpath('E:\Ephys\code\LWQ\LWQ_myfun');
        % addpath('E:\Ephys\code\LWQ\eeglab-develop','-begin');
        % rehash;
        % fprintf('eeglab:\n');
        % which eeglab -all
        % disp('0. environment set finish!');

%% 1.1. (option: TDT) Importing TDT data into Matlab
% ==================================================================
% ||----@ 命令行----                                               ||
% || 输入并启动eeglab                                               ||
% ||----代码--------                                               ||
% || 运行该节代码                                                   ||
% ==================================================================
% -------------------手动输入2个基本信息----------------------------///////////
dataPath = 'E:\Ephys\TDT\Subject1-261105-151704';     % <<< 修改此处：TDT数据路径
ann_text='20261105 Ca-SCA+ KA syst.+ TDT + MRI';           % <<< 修改此处：实验简介，作为最终绘图标题
%---------------------------------------------------------------/////////////
stim_intervals=[];
stimu_raw=[];
is_TDT=1; recording_no=0;
addpath(genpath('E:\Ephys\code\LWQ\TDTMatlabSDK\TDTSDK'),'-begin');
rehash;
fprintf('time2sample:\n');
which time2sample -all
cd(dataPath);
folderName = ['result' datestr(now, 'yyyymmdd')];% 生成日期文件夹名。用来存放输出的结果（如result20260723）
if ~exist(folderName, 'dir')
    mkdir(folderName);  % 若不存在则创建
end
cd (folderName);%进入result文件夹
%读取TDT数据, ~ 5 min
TDT_data = TDTbin2mat(dataPath);
streamName = 'RAWW';% 选择 RAWW
stream = TDT_data.streams.(streamName);
raw = double(stream.data);
fs = double(stream.fs);
fprintf('Stream: %s\n', streamName);
fprintf('Sampling rate: %.2f Hz\n', fs);
fprintf('Channels: %d\n', size(raw,1));
fprintf('Samples: %d\n', size(raw,2));
fprintf('Duration: %.2f s\n', size(raw,2)/fs);
%构建 EEGLAB 结构
EEG = eeg_emptyset();
EEG.data = raw*10e6;
EEG.srate = fs;
EEG.nbchan = size(raw, 1);
EEG.pnts = size(raw, 2);
EEG.trials=1;
EEG.xmin = 0;
EEG.xmax = (EEG.pnts - 1) / EEG.srate;
EEG.times = (0:EEG.pnts-1) / EEG.srate * 1000;
EEG.setname = ['TDT all evt'];
EEG.chanlocs = struct('labels', arrayfun(@(x) sprintf('Ch%d', x), ...
    1:EEG.nbchan, 'UniformOutput', false));
%读取trigger_onset
if isfield(TDT_data.epocs, 'PtC0') %如果存在MRI发送的trigger（PtC0不为空）
    onset_t = TDT_data.epocs.PtC0.onset;
    for i = 1:length(onset_t)
        EEG.event(i).type = 'trigger_onset';
        EEG.event(i).latency = onset_t(i)*fs;
        EEG.event(i).latency_sec = onset_t(i);
    end
else
    warning('TDT_data.epocs 中不存在字段 PtC0');
    onset_t = [];
end
% 检查并保存
EEG.setname = ['TDT raw'];
EEG = eeg_checkset(EEG);
[ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, 0);
%EEG = eeg_retrieve(ALLEEG, CURRENTSET);
eeglab redraw;
disp('added all trigger');

% EEG = my_trigger_merge(EEG, TDT_data,'WriteTxt', true);
EEG = my_trigger_merge(EEG, TDT_data,'Pattern','per volume','WriteTxt', true);
EEG.setname = ['TDT merged evt'];
EEG = eeg_checkset(EEG);
eeglab redraw;

clear stream; 
clear TDT_data; %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear raw;
rmpath(genpath('E:\Ephys\code\LWQ\TDTMatlabSDK\TDTSDK'));
disp('1. TDT data initialization finish!');
%% 1.2. (option: open ephys) Importing OpenEphys data into Matlab
% ==================================================================
% ||----@ 命令行----                                               ||
% || 输入并启动eeglab（注意！一定要先启动eeglab，不然报错）           ||
% ||----代码--------                                               ||
% || 运行该节代码                                                   ||
% ==================================================================
% -------------------手动输入4个基本信息----------------------------///////////
dataPath = 'E:\Ephys\2026-07-01_11-55-05';     % <<< 修改此处：open ephys数据路径
ann_text='20260701 KA ionto + Ephys';           % <<< 修改此处：实验简介，作为最终绘图标题
recording_no=1;                                % <<< 修改此处：%默认1. 如果有多个recording，指定所要分析的recording编号
%---------------------------------------------------------------/////////////
% add to path
addpath(genpath('E:\Ephys\code\LWQ\open-ephys-matlab-tools-v1300'));

cd(dataPath);
folderName = ['result' datestr(now, 'yyyymmdd')];% 生成日期文件夹名。用来存放输出的结果（如result20260723）
if ~exist(folderName, 'dir')
    mkdir(folderName);  % 若不存在则创建
end
cd (folderName);%进入result文件夹
session = Session(dataPath); 
node = session.recordNodes{1};
contMap = session.recordNodes{1, 1}.recordings{1, recording_no}.continuous;
cont = contMap('OE_FPGA_Acquisition_Board-100.Rhythm Data');
raw = cont.samples(:,:);
srate = session.recordNodes{1, 1}.recordings{1, recording_no}.info.continuous.sample_rate;

eegdata = double(raw);
EEG = pop_importdata('dataformat', 'array', ...
                     'data', eegdata, ...
                     'srate', srate, ...
                     'chanlocs', []);               
[ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, 0);      
eeglab redraw;
disp('1. open ephys data initialization finish!');
%% 2. preprocess_resampling
EEG = pop_resample(EEG,2000); % resampling to reduce computational burden, 30k --> 2k
EEG.setname=[EEG.setname '_r'];
EEG = eeg_checkset(EEG);
eeglab redraw;
EEG_suffix='r';
disp('2. resample finish !');
%% 3. 交互标记刺激事件，并保存。未经删减的刺激区间保存到parameters.mat的stim_raw变量
% ==========================================================================
% ||----@ EEGLAB----                                                      ||
% || Edit --> edit events mark bad channels --> OK                        ||
% || 找到刺激时间段，单击右键弹出event编辑框，填写刺激起止事件信息(s_on,s_off) ||
% || 注意：弹出的编辑框中，确保Event editing procedure选择 New               ||
% || 单击update structure                                                 ||
% ||----@ 代码 -----                                                      ||
% || 运行该节代码                                                          ||
% ==========================================================================
% 注：
%  - 提前安装VisEd插件
%  - 标记结果可在EEG.event下查看
%  - 如需保存event.txt, file-->export-->events to text file
%  - 如标错，点击EEG变量的event属性，找到要删的event编号i，命令行中运行EEG.event(i)=[];
EEG_suffix=[EEG_suffix 't'];
disp('3. stimulation event marked!');
%===================== PART 2 ===========================%%%%%%%%%%%%%
%% 4. 预处理-提取特定通道和时间段数据
% ==================================================================
% ||----@ EEGLAB----                                               ||
% || Plot --> Scroll                                               ||
% || 回顾数据详情（全局、细节）。选取要分析的时间和通道。判断是否notch   ||
% ||----代码--------                                                ||
% || 填写：                                                         ||
% ||   1) 标识一个用于后续分析的通道selected_ch                       ||
% ||   2) 标识三个用于显示的通道ch_show                               ||
% ||   3) 选择时间范围 (e.g. 5到220分钟，单位：秒)                    ||
% ||   4) 简单描述原始数据特征                                       ||
% ||   5) 判断是否需要notch                                         ||
% ==================================================================
% 注：
%  - 预处理需要根据数据具体情况来做
%  - 如果单通道不确定是否为噪声，需要频繁zoom in确认数据细节
%  - 重新生成EEG数据：
%    1列: 原始数据；
%    2列: notch后数据；
%    3列: denoise后数据; 
%    4列: 直线分隔线;
%    5列6列：其他两个通道
%-----------------------------------------
% ---------------选取要分析时间段、质量较好的3个通道----------------///////////
ch_show=[10 11 12];      % <<< 修改此处：scroll过一遍后填入, 显示3个通道
selected_ch=10;          % <<< 修改此处：scroll过一遍后填入, 分析1个通道
time_start = 5 * 60;     % <<< 修改此处：一般去掉前5min
time_end = 128 * 60;     % <<< 修改此处：根据实际情况填入,一般是信号时长
describe_sig='原始数据特征：存在tdt噪声'; % <<< 修改此处：描述信号特征
is_notch =1;             % <<< 修改此处：是否notch，默认1，即做notch
%---------------------------------------------------------------///////////
is_denoise=0;denoise_interval_sv=[];denoise_f_sv=[]; %声明变量，以免跳过denoise步骤时保存出错
%重新生成EEG数据：1列原始数据；2列notch后数据；3列denoise后数据; 4列直线分隔线; 5列6列：其他两个通道原始数据
EEG = pop_select(EEG, 'time', [time_start, time_end]);
ch_raw=1; ch_notch=2; ch_denoise=3; ch_seperate=4; ch_below_1=5; ch_below_2=6;
com_ch_idx=find(ch_show ~=selected_ch);
ch_below=ch_show(com_ch_idx);%除selected_ch以外的两个ch编号
%选中的通道的数据
EEG_d=EEG.data(selected_ch,:);
EEG_d_below_1=EEG.data(ch_below(1),:);
EEG_d_below_2=EEG.data(ch_below(2),:);
EEG = pop_select(EEG, 'channel', [1 2 3 4 5 6]);%为了显示方便。生成6通道EEG
EEG.data(ch_raw,:)=EEG_d;EEG.data(ch_notch,:)=EEG_d;EEG.data(ch_denoise,:)=EEG_d;%3个通道都是选中的通道
EEG.data(ch_seperate,:)=ones(1,length(EEG_d));%4通道是直线分隔线
EEG.data(ch_below_1,:)=EEG_d_below_1;
EEG.data(ch_below_2,:)=EEG_d_below_2;
EEG = eeg_checkset(EEG);
eeglab redraw;%EEG % 在命令窗口查看 EEG 结构体的信息，确认数据维度已改变
EEG_suffix=[EEG_suffix 'c'];
disp('4. channel & time selection finish!');
%% 5.1. 预处理-optional: TDT 去噪 1 去除梯度磁场噪声
% ========================================================================
% || 如果有无trigger段，可先跑第6步，删除无trigger段                        ||
% ||----@ EEGLAB----                                                     ||
% || Tools --> FMRIB Tools --> FASTR: Remove FMRI gradient artifacts     ||
% || 设置参数：                                                           ||
% ||     0 Hz                                                            ||
% ||     10 folds                                                        ||
% ||     30 window length                                                ||
% ||     slice; trigger_onset 或 trigger_merge                                            ||
% ||     勾选Advanced options，默认参数0.03，auto                         ||
% || 点OK运行。运行后plot查看结果。若不满意，修改参数重试                    ||
% || 运行该节代码                                                         ||
% ========================================================================
disp('marked s_on, event No.:');
find(strcmp({EEG.event.type}, 's_on')) % EEG.event(s_on_i).latency/EEG.srate
disp('marked s_off, event No.:');
find(strcmp({EEG.event.type}, 's_off'))
EEG_suffix=[EEG_suffix 't'];
disp('5.1. channel & time selection finish!');
%% 5.2. 预处理-optional: 去噪 2 notch陷波
% ==================================================================
% || 先运行该节代码                                                 ||
% || 弹窗输入notch频率 (50Hz及其整数倍谐波)                          ||
% ||----@ EEGLAB----                                               ||
% || Plot --> scroll                                               ||
% || 对比第一行（raw）和第二行（notch后），检验notch效果              ||
% ==================================================================
%-------------------------------------------
% optional, 判断是否notch。对所选用来分析的那个通道进行滤波
% 详细绘制频谱图----------------------
is_1HP=1;
data_segment = EEG.data(ch_raw,:);
[pxx, f] = pwelch(data_segment, hamming(round(EEG.srate*2)), [], [], EEG.srate);% 使用 pwelch 计算功率谱密度
% 绘制频率分布图
figure;
plot(f, 10*log10(pxx), 'b', 'LineWidth', 1.5);
xlim([0 500]); % 覆盖50Hz，100Hz和140Hz
xlabel('频率 (Hz)');
ylabel('功率谱密度 (dB)');
title(sprintf('notch前频率分布图 (%.1f-%.1f 秒)', 1, EEG.times(end)));
grid on;
keyboard;% 断点，方便看噪声频段
if is_notch == 1
% 1. 提取目标通道，创建一个临时 EEG 结构体
        % Notch滤波，弹窗输入多个中心频率，每个中心频率±2Hz带宽
        % 示例输入：50 250 → 两个notch：48-52 Hz，248-252 Hz
        % 1. 弹窗输入
        prompt = {'请输入Notch中心频率，空格分隔（例如 50 250）：'};
        dlgtitle = 'Notch滤波器设置';
        dims = [1 40];
        definput = {'50'};
        answer = inputdlg(prompt, dlgtitle, dims, definput);
        if isempty(answer)
            disp('用户取消输入，退出');
            return;
        end
        freq_str = answer{1};
        notch_list = str2double(strsplit(freq_str));
        notch_list = notch_list(~isnan(notch_list));
        if isempty(notch_list)
            errordlg('输入无效！请输入数字，空格隔开','输入错误');
            return;
        end
        EEG_temp = pop_select(EEG, 'channel', ch_raw);
        if is_1HP
            EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',1);
        end
        bw_half = 2;     % 每个notch中心频率 ± bw_half
        fprintf('==== Notch滤波配置 ====\n');
        for ii = 1:length(notch_list)
            f0 = notch_list(ii);
            f1 = f0 - bw_half;
            f2 = f0 + bw_half;
            fprintf('中心 %.1f Hz → 阻带 %.1f ~ %.1f Hz\n',f0,f1,f2);
            EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',f1,'hicutoff',f2,'revfilt',1); % 对临时数据进行notch滤波
        end
        % % 2. 对临时数据进行滤波
        % EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',1);
        % EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',48,'hicutoff',52,'revfilt',1); % 50Hz notch
        %  EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',98,'hicutoff',102,'revfilt',1); % 谐波notch（250Hz）
        %  EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',148,'hicutoff',152,'revfilt',1); % 谐波notch（150Hz）
        %  EEG_temp = pop_eegfiltnew(EEG_temp, 'locutoff',248,'hicutoff',252,'revfilt',1); % 谐波notch（250Hz）

% 将滤波后的数据放回EEG的第2通道，第3通道
EEG.data(ch_notch, :) = EEG_temp.data;
EEG.data(ch_denoise,:)=EEG.data(ch_notch,:);
end
EEG = eeg_checkset(EEG);
eeglab redraw;
% 备份和清理临时变量
EEG_notch_backup=EEG;
clear EEG_temp
% 详细绘制频谱图----------------------
data_segment = EEG.data(ch_notch,:);
[pxx, f] = pwelch(data_segment, hamming(round(EEG.srate*2)), [], [], EEG.srate);% 使用 pwelch 计算功率谱密度
% 绘制频率分布图
figure;
plot(f, 10*log10(pxx), 'b', 'LineWidth', 1.5);
xlim([0 500]); % 覆盖50Hz，100Hz和140Hz
xlabel('频率 (Hz)');
ylabel('功率谱密度 (dB)');
title(sprintf('notch后频率分布图 (%.1f-%.1f 秒)', 1, EEG.times(end)));
grid on;
EEG_suffix=[EEG_suffix 'n']; %notch
disp('5.2. denoise-1: notch finish!');
%% 5.3. 预处理-optional: 去噪 3. denoise 
% % ==================================================================
% % ||----@ EEGLAB----                                               ||
% % || Plot --> scroll                                               ||
% % || 判断是否有残余非50Hz噪声，需要进一步denoise                      ||
% % ||----@ 代码 -----                                               ||
% % || 相应填写is_denoise变量:                                        ||
% % ||    如果进一步denoise: 填 1                                     ||
% % ||    无需进一步denoise: 填 0                                     ||
% % || 如果需要进一步denoise：                                        ||
% % ||    1) 填写干扰起止时间（s）denoise_interval, 有多段则以分号隔开  ||
% % ||    2) scroll放大到0.1s，数周期个数，获得噪声频率大致范围         ||
% % ||    3) 运行该节代码                                             ||
% % ||    4) 查看弹出的频谱图，程序自动暂停，识别需要去掉的频段          ||
% % ||    5) 点continue或F5继续运行                                   ||
% % ||    5) 在弹出的窗口中，分别输入各干扰频段（Hz）                   ||
% % ||    6) 弹出滤波前后对比; scroll判断是否噪声滤除，而信号不受影响    ||
% % ||注：                                                           ||
% % ||    如果还有残余噪声，可以改变参数重新运行该节进行多次去噪          ||
% % ||    关注命令行输出，判断运行正确或报错                            ||
% % ==================================================================
% 1) -----------------填写是否denoise标识----------------///////////
is_denoise=0; % <<< 修改此处：0不需要denoise，1需要denoise
%-------------------------------------------------------///////////
% if ~is_denoise
%     EEG_temp = pop_select(EEG, 'channel', ch_denoise);
%     EEG_temp = pop_eegfiltnew(EEG_temp, 'hicutoff',300);% 20260825, change 300 --> 500Hz
%     EEG.data(ch_denoise, :) = EEG_temp.data;
%     clear EEG_temp;
% end
if is_denoise
    EEG.data(ch_notch, :) = EEG.data(ch_denoise, :) ;%第二列为当前数据情况，便于反复denoise
% 2) -----------------填写干扰起止时间--------------------///////////
    denoise_interval=[1983 2042];% <<< 修改此处：填写噪声时间段 (s)，如果有多段，以分号隔开
%-------------------------------------------------------///////////
    denoise_num=size(denoise_interval,1);% 提取时间段的数量
    % a. ========分别显示各干扰段原始信号的功率谱============
    % 根据功率谱，识别想要去除的噪声频段范围
    nCols = min(2, denoise_num);% 自动确定 subplot 布局（每行最多2个）
    nRows = ceil(denoise_num / nCols);
    figure;
    for k = 1:denoise_num
        start_sec = denoise_interval(k, 1);
        end_sec   = denoise_interval(k, 2);
        start_idx = round(start_sec * EEG.srate) + 1;
        end_idx = round(end_sec * EEG.srate);
        seg_orig_full = EEG.data(ch_notch, start_idx:end_idx);% 提取该时间段的数据%%%%%%%%%%
        % 分别显示原始信号的功率谱（各干扰段）
        [pxx_orig, f] = pwelch(seg_orig_full, hamming(round(EEG.srate*2)), [], [], EEG.srate);
        subplot(nRows, nCols, k);        
        plot(f, 10*log10(pxx_orig), 'b', 'LineWidth', 1.2); hold on;
        xlabel('Frequency (Hz)');
        ylabel('Amplitude');
        title(sprintf('Segment %d: [%d, %d]', k, start_sec, end_sec));
        grid on;
        xlim([0, 500]);
    end
    sgtitle('Spectra of Each Time Segment (Subplot)');
    % b. =====交互输入各噪声段所需的滤波频段================
    % 循环弹出输入窗口
    keyboard;% 断点，方便看噪声频段
    for k = 1 : denoise_num
        idx_start = denoise_interval(k, 1);
        idx_end   = denoise_interval(k, 2);
        dlg_title = sprintf('设置滤波频段 - 段 %d [%d ~ %d]', k, idx_start, idx_end);
        fprintf('\n%s\n', dlg_title);
        prompt = {
            sprintf('段 %d：低截止频率 (Hz)', k), ...
            sprintf('段 %d：高截止频率 (Hz)', k)
            };
        num_lines = 1;
        default_answer = {'138', '142'};   % 默认值
        GUI_answer = inputdlg(prompt, dlg_title, num_lines, default_answer);
        if isempty(GUI_answer)
            error('用户取消了输入。');% 若用户取消，则报错或退出
        end
        low_cut  = str2double(GUI_answer{1});
        high_cut = str2double(GUI_answer{2});

        if isnan(low_cut) || isnan(high_cut)
            error('请输入有效数字。');% 检查输入合法性（非数字则报错）
        end
        denoise_f(k, :) = [low_cut, high_cut];% 存储
        fprintf('段 %d：去噪频段 [%.2f, %.2f] Hz\n', k, low_cut, high_cut);
    end
    % c. =======处理局部干扰（仅处理特定时间段）,并绘制前后对比图=======
    for k=1:denoise_num
        start_sec = denoise_interval(k, 1);start_idx = round(start_sec * EEG.srate) + 1;
        end_sec   = denoise_interval(k, 2);end_idx = round(end_sec * EEG.srate);
        % 检查索引是否有效
        if start_idx > 1 && end_idx <= size(EEG.data, 2)
                denoise_band=[denoise_f(k,1) denoise_f(k,2)];
                seg_orig = EEG.data(ch_notch, start_idx:end_idx);
                % 对这一段进行窄带陷波（如果干扰频段多，则分次滤除）
                seg_filt = bandstop(seg_orig, denoise_band, EEG.srate);
                % 300Hz低通滤波,去除陷波带来的高频噪声(lowpass函数，'ImpulseResponse','fir' 可确保零相位失真（与 eegfiltnew 类似）
                seg_filt = lowpass(seg_filt, 500, EEG.srate, 'ImpulseResponse','fir'); % 20260825 change 300 --> 500Hz
                % ----- 构建淡入淡出窗（避免边界突变伪迹） -----
                fade_len = round(0.5 * EEG.srate);% 过渡长度设为 0.5 秒（可根据需要调整）
                % 确保过渡长度不超过片段总长的 1/3（防止过渡区重叠）
                if fade_len > floor(size(seg_orig, 2) / 3)
                    fade_len = floor(size(seg_orig, 2) / 3);
                end
                w = ones(1, size(seg_orig, 2));% 生成滤波信号的权重向量w（从0渐变到1再渐变回0）
                if fade_len > 0
                    w(1:fade_len) = linspace(0, 1, fade_len);        % 开始段：原始信号逐渐过渡到滤波信号
                    w(end-fade_len+1:end) = linspace(1, 0, fade_len);% 结束段：滤波信号逐渐过渡回原始信号
                end
                seg_final = seg_orig .* (1 - w) + seg_filt .* w; %执行平滑融合：原始信号*(1-w)+滤波信号*w
                EEG.data(ch_denoise, start_idx:end_idx) = seg_final; % 将处理后的片段覆盖回原始数据
                disp(['已处理 ', num2str(start_sec), '-', num2str(end_sec), ' 秒的干扰（带平滑过渡）']);
        else
            disp('警告：指定的时间范围超出数据长度，跳过处理。');
        end
        disp(['=== 局部denoise完成: Seg' num2str(k) ' ===']);
        EEG_suffix=[EEG_suffix 'd']; %denoise后
        denoise_interval_sv=[denoise_interval_sv;denoise_interval];
        denoise_f_sv=[denoise_f_sv;denoise_f];
        % d. ======绘图对比：滤波前后(ch_notch与ch_denoise进行对比)========
        figure('Name', '滤波前后对比', 'Position', [100, 100, 1200, 800]);
        % --- 子图1：时域波形对比（显示整段或局部） ---
        % 为了看清细节，这里显示包含干扰段的一小段范围（比如干扰段前后扩展10秒）
        plot_start = max(1, start_sec - 10);
        plot_end = min(EEG.xmax, end_sec + 10);
        plot_idx = round(plot_start * EEG.srate) + 1 : round(plot_end * EEG.srate);
        time_axis = (plot_start:1/EEG.srate:plot_end-1/EEG.srate)';  % 时间向量
        subplot(2,1,1);
        plot(time_axis, EEG.data(ch_notch, plot_idx), 'Color', [0 0 1 0.5], 'LineWidth', 0.8); hold on;% 绘制ch_notch通道信号
        plot(time_axis, EEG.data(ch_denoise, plot_idx), 'Color', [1 0 0 0.5], 'LineWidth', 1.2);% 绘制ch_denoise信号
        xlabel('时间 (秒)'); ylabel('幅值 (µV)');
        title('时域波形对比（含干扰段）');
        legend('原始', '滤波后', 'Location', 'best');
        grid on; xlim([plot_start, plot_end]);
        % --- 子图2：功率谱密度对比（使用 pwelch） ---
        subplot(2,1,2);
        % 计算原始信号的功率谱（整段或干扰段，这里以干扰段为例）
            seg_orig_full = EEG.data(ch_notch, start_idx:end_idx);
            [pxx_orig, f] = pwelch(seg_orig_full, hamming(round(EEG.srate*2)), [], [], EEG.srate);
            plot(f, 10*log10(pxx_orig), 'b', 'LineWidth', 1.2); hold on;
        % 计算滤波后信号的功率谱（相同段）
        seg_filt_full = EEG.data(ch_denoise, start_idx:end_idx);
        [pxx_filt, ~] = pwelch(seg_filt_full, hamming(round(EEG.srate*2)), [], [], EEG.srate);
        plot(f, 10*log10(pxx_filt), 'r', 'LineWidth', 1.5);
        xlabel('频率 (Hz)'); ylabel('功率谱密度 (dB)');
        title('频谱对比（干扰段 140Hz 附近）');
        %xlim([130 150]);  % 聚焦 140Hz
        legend('原始', '滤波后', 'Location', 'best');
        grid on;
        % 显示整体效果
        title_tx=['预处理前后对比: Seg' num2str(k)];
        sgtitle(title_tx);
    end
end
% ---------------------low pass 300Hz-----------------------
% % 参数设定
%     srate=EEG.srate;
%     cutoff = 300;            % -6dB 截止频率
%     trans_bw = 100;          % 过渡带宽度，先设宽一些（Hz）
%     dev = 0.001;             % 对应约 -60 dB 阻带衰减（比 Hamming 的 -53 dB 更低）
% 
%     % 计算 Kaiser 窗的 beta 参数和所需阶数
%     beta = pop_kaiserbeta(dev);
%     order = pop_firwsord('kaiser', srate, trans_bw, dev);
% 
% 
%     % 应用 Kaiser 窗 FIR 低通滤波
%     EEG_temp = pop_select(EEG, 'channel', ch_denoise);    
%     EEG_temp = pop_firws(EEG_temp, 'fcutoff', cutoff, 'ftype', 'lowpass', ...
%         'wtype', 'kaiser', 'warg', beta, 'forder', order);
%     EEG.data(ch_denoise, :) = EEG_temp.data;
%     clear EEG_temp;
    EEG_temp = pop_select(EEG, 'channel', ch_denoise);
    EEG_temp = pop_eegfiltnew(EEG_temp, 'hicutoff',300);% 20260825, change 300 --> 500Hz
    EEG.data(ch_denoise, :) = EEG_temp.data;
    clear EEG_temp;
%-----------------------------
9
disp('5.3. denoise-2: segmented denoise finish!');
%% 可选。视情况运行：绘图显示特定时间段数据的频谱
srate=EEG.srate;
start_sec = 500; %想要显示的时间段，开始
end_sec = 1500; %想要显示的时间段，结束
show_ch=ch_denoise;
%show_ch=ch_raw;
start_idx = round(start_sec * srate) + 1;
end_idx = round(end_sec * srate);
% 提取这段数据
data_segment = EEG.data(show_ch,start_idx:end_idx);
% 使用 pwelch 计算功率谱密度
[pxx, f] = pwelch(data_segment, hamming(round(srate*2)), [], [], srate);
% 绘制频率分布图
figure;
plot(f, 10*log10(pxx), 'b', 'LineWidth', 1.5);
xlim([0 500]); % 覆盖50Hz，100Hz和140Hz
xlabel('频率 (Hz)');
ylabel('功率谱密度 (dB)');
title(sprintf('频率分布图 (%.1f-%.1f 秒)', start_sec, end_sec));
grid on;
%% 6. 回到plot-->scroll窗，选中所有伪迹段（包括ionto.伪迹）并reject
% ==========================================================================
% ||----@ EEGLAB----                                                       ||
% || plot --> scroll                                                       ||
% || 手动标出伪迹（鼠标左键拖选），并reject。                                 ||
% || 所有伪迹都reject后，重新plot-->scroll，遍历，检查是否有残余伪影           ||
% ||----@ 代码 -----                                                       ||
% || 运行该节代码                                                           ||
% ==========================================================================
% 注：
%  - 伪迹范围只需要针对我们选定后续分析的ch即可（如ch3）
%  - 鼠标左键拖选，可以执行选中/取消选中操作
%  - 完成后，运行下列代码
s_on_id=find(strcmp({EEG.event.type}, 's_on'));
for i=1:length(s_on_id)
    s_on_new(i)=EEG.event(s_on_id(i)).latency/2000;
end
s_off_id=find(strcmp({EEG.event.type}, 's_off'));
for i=1:length(s_off_id)
    s_off_new(i)=EEG.event(s_off_id(i)).latency/2000;
end
stim_intervals=[s_on_new' s_off_new'];
EEG_suffix=[EEG_suffix 'a']; % 删去artifact后
disp('6. artifact removal finish!');
%% 7. 保存数据
save_EE7G_name=['EEG_' EEG_suffix '.mat'];%save_EEG_name=['EEG_' EEG.setname '.mat'];
EEG.setname=EEG_suffix;
save(save_EEG_name,'EEG'); %保存EEG结构
if is_notch || is_denoise
    d_idx=3;
else
    d_idx=1;
end
d_eeg=EEG.data(d_idx,:);%保存d_eeg
save(['ch' num2str(selected_ch) '_d_eeg' '.mat'],'d_eeg');
disp(['channel no.' num2str(selected_ch) ' of EEG data imported as d_eeg']);
pop_expevents(EEG,[pwd '\preprocess_event_' EEG_suffix '.txt']); % 保存预处理阶段所有event
%保存stim_intervals
s_idx = find(strcmp({EEG.event.type}, 's_on'));% 找到所有类型为 's_on' 的事件索引
if isempty(s_idx)
    error('s_on not marked! Mark again!');
else
    s_on_raw = [EEG.event(s_idx).latency]/EEG.srate;
end
s_idx = find(strcmp({EEG.event.type}, 's_off'));% 找到所有类型为 's_off' 的事件索引
if isempty(s_idx)
    error('s_off not marked! Mark again!');
else
    s_off_raw = [EEG.event(s_idx).latency]/EEG.srate;
end
stimu_raw=[s_on_raw' s_off_raw'];
stim_intervals=stimu_raw;
% 保存交互参数到.mat和.xlsx文件
matFile = 'parameter.mat';
% 加载已有变量（若文件不存在则为空结构）
if exist(matFile, 'file') == 2
    S = load(matFile);
else
    S = struct();
end
% 变量列表
varNames = {'dataPath','ann_text','describe_sig','stimu_raw','stim_intervals', ...
            'selected_ch','ch_show','recording_no','time_start','time_end', ...
            'is_notch','is_denoise','denoise_interval_sv','denoise_f_sv','EEG_suffix'};
% 逐变量检查，存在则写入，缺失则跳过并警告
savedNames  = {};
skippedNames = {};
for k = 1:numel(varNames)
    name = varNames{k};
    if exist(name, 'var') == 1
        S.(name) = eval(name);        % 仅在脚本/函数工作区内求值
        savedNames{end+1} = name;     %#ok<SAGROW>
    else
        skippedNames{end+1} = name;   %#ok<SAGROW>
        warning('变量 %s 未声明，已跳过（parameter.mat 中该字段保持原值或不存在）', name);
    end
end
% 整体保存，保留文件内其他所有变量（含 s_on_events）
save(matFile, '-struct', 'S');
fprintf('已保存 %d 个变量到 %s\n', numel(savedNames), matFile);
if ~isempty(skippedNames)
    fprintf('跳过未声明变量 %d 个：%s\n', numel(skippedNames), strjoin(skippedNames, ', '));
end
% ---------- 导出到 parameters.xlsx ----------
% 只导出实际保存成功的变量（方案C下缺失变量已被跳过）
xlsxNames  = savedNames(:);                 % 列向量：变量名
xlsxValues = cell(numel(savedNames), 1);
for k = 1:numel(savedNames)
    xlsxValues{k} = S.(savedNames{k});      % 取写入结构体后的值
end
T = table(xlsxNames, xlsxValues, 'VariableNames', {'Variable', 'Value'});  % 两列：变量名，值
xlsxFile = fullfile(pwd, 'parameters.xlsx');                               % 拼接完整文件名
writetable(T, xlsxFile);                                                   % 保存为 Excel 格式
fprintf('已导出变量表到 %s\n', xlsxFile);
disp(['7. 参数已保存至: ' folderName]);
disp('congratuations! all preprocessing finish! Go to LLspk_seizure.m');
%tada
% 跳转到tempo_spec_plot_2和LLspk_seizure_3.m（标记spike）




%%=========================视需要运行=====================================================
%% 将trigger_onset输出到txt保存%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% 格式为：type latency latency_sec
trigger_e_File = 'trigger_onset.txt';
fid = fopen(trigger_e_File, 'w');
% 表头
fprintf(fid, 'event\latency\latency_sec\n');
for i = 1:length(EEG.event)
    % 只提取 trigger_onset
    if strcmpi(string(EEG.event(i).type), 'trigger_onset')
        % latency：采样点
        latency = EEG.event(i).latency;
        % latency_second：转换为秒
        latency_second = EEG.event(i).latency_sec;
        % 写入 TXT
        fprintf(fid, '%s\t%.3f\t%.6f\n', ...
            string(EEG.event(i).type), ...
            latency, ...
            latency_second);
    end
end
fclose(fid);
fprintf('trigger_onset 已保存到：%s\n', trigger_e_File);

%%
% %% 1,2,3 code完全分析完，退出MATLAB前运行，移除代码路径
% rmpath('E:\Ephys\code\LWQ\eeglab-develop');
% rmpath(genpath('E:\Ephys\code\LWQ\open-ephys-matlab-tools-v1300'));
% disp('codepath removed! OK to close');