%% created by Liao Wenqing 2026-11-26 13:30
%% 0. 加载处理结果和参数，检查所需变量和结果路径
% ================================================================================
% ||----@ 左上角Current Folder中，找到预处理生成的如下文件，双击并加载：             ||
% ||    例如存放在 E:\Ephys\2026-06-09_12-03-16\result20260914                    ||
% || 1) parameters.mat  （这里保存了stim_intervals, ann_text, data_Path）         ||
% || 2) EEG_*.mat        (这是想要分析的, 之前保存的EEG_*.mat）                    ||
% || 3) ch*_d_eeg.mat    (这是想要分析的, 之前保存的d_eeg）                        ||
% || 回到想要分析数据的文件夹路径，例如 E:\Ephys\2026-06-09_12-03-16                ||
% ================================================================================
% 需要检查的变量名
% addpath('E:\Ephys\code\LWQ\LWQ_myfun');
var_names = {'EEG','stim_intervals', 'd_eeg', 'ann_text', 'dataPath'};
for i = 1:length(var_names)
    vname = var_names{i};
    if ~exist(vname, 'var') || isempty(eval(vname))% 先检查变量是否存在，再判断是否为空（短路或保证安全）
        error('变量 %s 未声明或为空，请检查数据。', vname);
    end
end
disp('所有变量均已声明且非空，继续执行result文件夹创建...');
folderName = "result" + string(datetime('now', 'Format', 'yyyyMMdd'));% 创建文件夹，若已存在则跳过并提示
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
disp('0. variable and route check done!');
%% 1. 初始化
% ================================================================================
% || 命令行输入eeglab并回车，打开eeglab                                            ||
% || File --> load existing dataset，右下角选择All Files--> 选择EEG_*.mat并打开    ||
% || 确定基线起止时间（默认0到第一个刺激开始）。一般时长20-30min                      ||
% || 运行代码                                                                     ||
% || 弹出的窗口中，输入baseline的起止时间（默认为 1~第一个刺激开始）                  ||
% ================================================================================
llw=0.02; % LL计算窗宽20ms
dur=0.02; % 间隔<20ms的spike被合并
sfx=EEG.srate; % EEGlab降采样后的采样率
% 弹窗指定baseline的起止时间
defaultAns = {sprintf('%.1f', 300), sprintf('%.1f', stim_intervals(1))};
prompt = {'baseline 起始时间 (s):', 'baseline 结束时间 (s):'};
dlgTitle = '输入 Baseline 时间区间';
numLines = 1;
while true
    answer = inputdlg(prompt, dlgTitle, numLines, defaultAns);
    if isempty(answer)
        fprintf('用户取消输入，程序退出。\n');
        return;
    end
    baselineStart = str2double(answer{1});
    baselineEnd   = str2double(answer{2});
    if isnan(baselineStart) || isnan(baselineEnd)
        errMsg = '输入必须为数字，请重新输入。';
    elseif baselineStart < 0 || baselineStart >= numel(d_eeg)/sfx
        errMsg = '起始时间超出数据范围，请重新输入。';
    elseif baselineEnd <= baselineStart || baselineEnd > numel(d_eeg)/sfx
        errMsg = '结束时间无效（须大于起始时间且在数据范围内），请重新输入。';
    else
        break;
    end
    uiwait(errordlg(errMsg, '输入无效'));
    defaultAns = answer;
end
baseline_duration = [baselineStart, baselineEnd];
n_baseline=round(baselineStart*sfx)+1 : round(baselineEnd*sfx);
d_eeg=d_eeg-median(d_eeg(n_baseline));    %基线中位数校正到0
numsamples=round(llw*sfx);                % 窗内样本点数
nhf=floor(numsamples/2);                         %半窗样本点数
disp('1. value initialized!');
%% 2. 计算每个样本点的特征值（L  slp_all  is_pk_win），马氏聚类（~20min），合并peak
% 2.1 LINE-LENGTH TRANSFORM。计算每个样本点的LL值
%设置滑动窗，计算窗内LL，并存储为窗中心点的LL值。开始半窗和结束半窗设为NaN
L=nan(1,length(d_eeg));                   % L与d等长
for i=(1+nhf):(length(d_eeg)-nhf)
  L(i)=sum(abs(diff(d_eeg(i-nhf:i+nhf))));%每个采样点，设置滑动窗，计算窗内线长
end 
disp('    a. LINE-LENGTH TRANSFORM calculated...');
% 2.2 计算每个样本点的slp_all值
%设置滑动窗，计算窗内斜率slp，并存储为窗中心点的slp_all值。开始半窗和结束半窗设为NaN
slp_all=nan(1,length(d_eeg));             %slp_all与d等长
for i=(1+nhf):(length(d_eeg)-nhf+1)
    dwin=d_eeg(i-nhf:i+nhf-1);            %窗内d值
    [max_dwin,Imax]=max(dwin);
    [min_dwin,Imin]=min(dwin);
    if abs(Imax-Imin)==0
        slp_all(i)=0; 
        else slp_all(i)=(max_dwin-min_dwin)/(Imax-Imin);%每个采样点，设置滑动窗，计算窗内slp
    end
end 
disp('    b. slope calculated...');
%2.3 判断是否为窗内最大峰值
% 对每个样本点生成滑动窗，判断是否是窗内峰值（不低于最大值的90%）。判断结果存在is_pk_win
is_pk_win=false(1,length(d_eeg));         %is_pk_win与d_eeg等长
for i=(1+nhf):(length(d_eeg)-nhf+1)
    dwin=d_eeg(i-nhf:i+nhf-1);            %窗内d值
    if abs(d_eeg(i))>=max(abs(dwin))*0.9
        is_pk_win(i)=true;
    end
end 
disp('    c. Is window peak calculated...');

% 2.4. 构造干净的 Xbase（整行清洗，三列等长）
Xnew_raw = [L(:), d_eeg(:), slp_all(:)];
baseMask = false(size(L)); baseMask(n_baseline) = true;
Xbase_raw = Xnew_raw(baseMask, :);
valid = all(isfinite(Xbase_raw), 2) & any(Xbase_raw ~= 0, 2);
Xbase = Xbase_raw(valid, :);
if size(Xbase,1) < 10
    warning('基线有效峰仅 %d 个，马氏距离不可靠', size(Xbase,1));
end

Xbase_disp(Xbase);


% 稳健标准化（治量纲差异，也让 robustcov 更稳）
mu_s = median(Xbase,1);
s_s  = 1.4826*mad(Xbase,0,1); s_s(~isfinite(s_s) | s_s==0) = 1;
XbaseZ = (Xbase - mu_s)./s_s;
XnewZ  = (Xnew_raw - mu_s)./s_s;

% %改d_eeg权重
% w = 10;   % 幅值权重，>1 放大，<1 削弱
% XbaseZ(:,2) = XbaseZ(:,2) * w;
% XnewZ(:,2)  = XnewZ(:,2)  * w;

disp('    d. Xbase 构造完成...');
% 2.5. 马氏距离判定
k = 3.0;                                  % 经验系数，不用 3.37
mu = median(XbaseZ,1);               
if size(XbaseZ,1) >= 3*size(XbaseZ,2)   % 样本至少 3 倍维数
    Sigma = robustcov(XbaseZ);          % 这一步运行~10min
else
    warning('基线峰太少，robustcov 不可靠，回退相关阵');
    Sigma = corrcoef(XbaseZ);
end
%-----------------------------
if any(isnan(Sigma(:))) || any(isinf(Sigma(:))) || rcond(Sigma) < 1e-12
    warning('Sigma 退化/含NaN，回退相关阵');
    R = corrcoef(XbaseZ);
    if any(isnan(R(:))), R = eye(size(XbaseZ,2)); end
    Sigma = R;
end

% % 退化/含NaN 检查（保留原逻辑，但回退时用对角阵而非相关阵）
% if any(isnan(Sigma(:))) || any(isinf(Sigma(:))) || rcond(Sigma) < 1e-12
%     warning('Sigma 退化/含NaN，回退对角阵');
%     Sigma = diag(diag(corrcoef(XbaseZ)));
%     if any(isnan(Sigma(:))), Sigma = eye(size(XbaseZ,2)); end
% end
% 
% % >>> 关键改动：去掉特征间相关性，只保留各维方差 <<<
% Sigma = diag(diag(Sigma));

%-------------------
Sinv = pinv(Sigma);
dBase = mahalDist(XbaseZ, mu, Sinv);
thrD  = median(dBase) + k*1.4826*mad(dBase,0);
if ~isfinite(thrD)
    thrD = sqrt(chi2inv(0.99, size(XbaseZ,2)));
end
d = mahalDist(XnewZ, mu, Sinv);
isSpike = d > thrD;
fprintf('    基线峰%d, thrD=%.3f, 检出%d\n', size(Xbase,1), thrD, sum(isSpike));
spike_value=[];spike_loc=[];spike_time=[];
idx = isSpike(:)' & is_pk_win(:)';
spike_loc = (find(idx))';        % 所有为1的样本序号（列向量）
spike_value=d_eeg(spike_loc)';
disp('    e. 马氏判定完成...');
%{
            % %--------------合并太近的peak-----------------
            % s=size(spike_loc,1);indx=false(s,1);
            % i = 1;
            % while i <= s
            %     %找出从i开始连续邻近的簇
            %     j = i + 1;
            %     while j <= s && (spike_loc(j) - spike_loc(j-1)) <= sfx * dur
            %         j = j + 1;
            %     end
            %     %现在簇为i:j-1
            %     if j > i + 1 %如果簇内多于1个点，只保留L最大的
            %         %在簇内找L最大值对应的局部索引
            %         seg=i:(j-1);
            %         [~, idx] = max(d(spike_loc(seg)));
            %         %将簇内所有点标记为不保留
            %         indx(seg)=true;
            %         % indx(i+idx-1)=false;
            %         indx(seg(idx))=false;
            %     end
            %     i = j;%移动到下一个簇
            % end
            % %记录当前样本点是否在merge步骤被删除
            % is_pk_merged=zeros(1,length(d_eeg)); %is_pk_merged与d_eeg等长
            % is_pk_merged(spike_loc)=1;%merge前，识别为spike的样本点标记为1
            % %删除merge掉的spike
            % spike_loc(indx)=[];spike_value(indx)=[];%merge结束
            % is_pk_merged(spike_loc)=is_pk_merged(spike_loc)+1;%标记为spike并被merge步骤得到保留的，标记为2；在merge步骤被删除的，仍为1
            % %计算实际时间
            % spike_time=spike_loc/sfx;
            % disp('6. spike detection finish!');
%}
%2.5 合并太近的peak（无去重）
spike_loc   = spike_loc(:);
spike_value = spike_value(:);
nPk = numel(spike_loc);
N=numel(d_eeg);
scoreOf = d(spike_loc); scoreOf = scoreOf(:);   % 用马氏距离打分
keep = true(nPk,1);
lastKept = 1;
for i = 2:nPk
    if (spike_loc(i) - spike_loc(lastKept)) <= sfx*dur
        if scoreOf(i) > scoreOf(lastKept)
            keep(lastKept) = false; lastKept = i;
        else
            keep(i) = false;
        end
    else
        lastKept = i;
    end
end
is_pk_merged = zeros(N,1);
is_pk_merged(spike_loc) = 1;
spike_loc   = spike_loc(keep);
spike_value = spike_value(keep);
is_pk_merged(spike_loc) = is_pk_merged(spike_loc)+1;
spike_time = spike_loc/sfx;
disp('    f. 合并完成...');
disp('2. spike detection finish!');

function d = mahalDist(X, mu, Sinv)
    D = X - mu;
    d = sqrt(sum((D*Sinv).*D, 2));
end
%% 3. 将检测到的spike输出到txt，便于EEGlab导入。
% 格式为：type latency value
n = size(spike_time,1);% 数据长度
col1 = repmat({'spike'}, n, 1);  % 构造type列，字符串列，元胞数组
% 新建文件并写入（'w' 模式会自动创建新文件或覆盖旧文件）
timestamp=datestr(now,'yyyymmdd_HHMMSS');
outfile_name=sprintf(['LLspike',timestamp '.txt']);
fid = fopen(outfile_name, 'w');
if fid == -1
    error('无法创建文件，请检查路径权限。');
end
% 逐行写入：字符串、浮点数、浮点数（保留4位小数）
for i = 1:n
    fprintf(fid, '%s\t%.4f\t%.4f\n', col1{i}, spike_time(i), spike_value(i));
end
fclose(fid);
disp(['3. 文件' outfile_name '已成功创建!']);
%% 4. seizure检测（依据：Spike频率和持续时间）与绘图
% 4.1 计算spike频率 --> 5s窗滑动平均 --> seizure检测阈值：3Hz、持续5s
% seizure阈值参数设置
seizure_threshold = 5; %spike发放频率不低于3Hz
min_duration = 5;      % 至少连续5秒
T = ceil(max(spike_time));
edges = 0:T;
spk_counts_org = histcounts(spike_time, edges);%每秒的spike计数
spk_counts = movmean(spk_counts_org,min_duration);%5s窗滑动平均
above = spk_counts >= seizure_threshold;
% 找连续区间
f_d = diff([0, above, 0]);
start_idx = find(f_d == 1);
end_idx   = find(f_d == -1) - 1;
% 计算持续秒数
duration = end_idx - start_idx + 1;
% 筛选持续时间 >= min_duration
valid = duration >= min_duration;
start_idx = start_idx(valid);
end_idx   = end_idx(valid);
duration  = duration(valid);
% 保存结果
seizure_intervals = [start_idx(:), end_idx(:), duration(:)];
for i = 1:size(seizure_intervals,1)
    fprintf('第 %d 段：%d s ~ %d s (持续 %d s)\n',i, seizure_intervals(i,1), seizure_intervals(i,2), seizure_intervals(i,3));
end
disp('seizure detection finish...');
my_spk_plot(spk_counts,seizure_threshold,stim_intervals,seizure_intervals,min_duration,ann_text);

        % % 4.2. 绘图spike frequency和seizure interval结果
        % % ------------------ 绘图 ------------------
        % disp('plot spike detection result:');
        % fig_seizure = figure('Name', 'Spike Frequency and Seizure Intervals','NumberTitle', 'on', 'Position', [100, 100, 1200, 600]);
        % ax = gca;                                % 获取当前坐标轴句柄
        % hold(ax, 'on');                          % 显式保持叠加绘制
        % % 1) 绘制原始曲线
        % plot(1:length(spk_counts), spk_counts, 'b-', 'LineWidth', 1.5);
        % % 2) 绘制阈值线
        % yline(seizure_threshold, 'r--', 'Threshold');
        % % 获取坐标轴范围（供填充和文字定位使用）
        % y_lim = ylim(ax);
        % x_lim = xlim(ax);   % 初始范围可能随着绘图自动调整，但之后我们不再改变
        % % 3) 绘制刺激时间段标识（浅绿色背景）—— 放在 curve 之后，保证高度正确
        % stim_colors = [0.5, 0.9, 0.5];  % 浅绿色
        % for i = 1:size(stim_intervals, 1)
        %     x_fill = [stim_intervals(i,1), stim_intervals(i,2), stim_intervals(i,2), stim_intervals(i,1)];
        %     y_fill = [y_lim(1), y_lim(1), y_lim(2), y_lim(2)];
        %     fill(x_fill, y_fill, stim_colors, 'FaceAlpha', 0.25, 'EdgeColor', 'none');
        % end
        % % 4) 绘制癫痫区间（红色）--高亮符合条件的区间（填充背景）
        % for i = 1:size(seizure_intervals,1)
        %     x = [seizure_intervals(i,1), seizure_intervals(i,2), seizure_intervals(i,2), seizure_intervals(i,1)];
        %     y = [y_lim(1), y_lim(1), y_lim(2), y_lim(2)];
        %     fill(ax, x, y, 'r', 'FaceAlpha', 0.2, 'EdgeColor', 'none');
        %     %区间标号
        %     text(ax, mean([seizure_intervals(i,1), seizure_intervals(i,2)]),y_lim(2)*0.95,sprintf('%d',i),'HorizontalAlignment','center','FontWeight','bold','Color','r');
        % end
        % hold(ax, 'off');
        % % 5) 添加坐标轴标签
        % xlabel(ax, 'time (s)');
        % ylabel(ax, 'spike per second');
        % title(ax, 'Spike frequency dynamics and seizure period');
        % grid(ax, 'on');
        % % ------------------ 在图中显示检测结果 ------------------
        % info_text = sprintf('%d seizure intervals (>=%d Hz, >= %d s)', ...% 第一行：统计信息
        %     size(seizure_intervals,1), seizure_threshold, min_duration);
        % %(下面for循环的3行，用于显示每个seizure interval的详细信息)
        % % for i = 1:size(seizure_intervals,1)% 后续每一行：各区间
        % %     info_text = sprintf('%s\n%d: %d-%d s (%d s)', info_text, i, seizure_intervals(i,1), seizure_intervals(i,2), seizure_intervals(i,3));
        % % end
        % x_lim = xlim;% 获取坐标轴范围
        % y_lim = ylim;
        % %首先，使用 text 函数在指定位置创建文字
        % x_text = x_lim(1) + 0.02 * (x_lim(2) - x_lim(1));% 位置定义在坐标轴的数据空间中
        % y_text = y_lim(2) - 0.02 * (y_lim(2) - y_lim(1));
        % hText = text(ax, x_text, y_text, info_text, ...% 创建 text 对象，先不设置背景色
        %     'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', 'FontSize', 10, 'FontName', 'Arial', 'Margin', 6, 'BackgroundColor', 'none', ...      % 关键：文字本身背景透明
        %     'EdgeColor', 'none');               % 关键：文字本身无边框
        % %然后，在文字下方创建一个半透明的矩形 (patch) 作为背景
        % text_extent = get(hText, 'Extent');% 获取 text 对象的范围，单位是数据坐标
        % patch(ax, [text_extent(1), text_extent(1)+text_extent(3), ...% 基于 text 的范围创建 patch
        %                 text_extent(1)+text_extent(3), text_extent(1)], [text_extent(2), text_extent(2), text_extent(2)+text_extent(4), text_extent(2)+text_extent(4)], ...
        %                'w', 'FaceAlpha', 0.6,  'EdgeColor', 'k','LineWidth', 0.5);  % 背景颜色（白色）;【关键】设置透明度;边框颜色;边框宽度
        % uistack(hText, 'top');% 最后，确保文字显示在矩形之上
        % ext=text_extent;% 显示annotation
        % x_ann=ext(1);
        % y_ann = ext(2) + ext(4) + 0.02 * (y_lim(2) - y_lim(1));  % 顶部 + 小偏移
        % text(ax, x_ann, y_ann, ann_text, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...  % 使文本从该点向上绘制
        %     'BackgroundColor', 'w', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold','Color', 'k');
disp('4. plot finish!');

%% 5. 保存和输出
timestamp=datestr(now,'HHMMSS');
% 1) 保存运行中设置的参数
save('LLspk_setting.mat','sfx','llw','dur','seizure_threshold','min_duration','spike_loc','spike_time','spike_value','baseline_duration');
% 2) 保存计算中间结果，以备后续检查
save('LLspk_intermediate_result.mat','L','d_eeg','slp_all','is_pk_win','is_pk_merged');
% 3) seizure interval写入excel
% 表格：段号、开始、结束、持续时间）
T = table((1:size(seizure_intervals,1))', seizure_intervals(:,1), seizure_intervals(:,2), seizure_intervals(:,3), 'VariableNames', {'段号', '开始时间_s', '结束时间_s', '持续时间_s'});
filename = ['seizure_intervals' timestamp '.xlsx'];
writetable(T, filename);
                % % 4) 保存seizure图像（使用句柄 fig_seizure）
                % % 保存矢量图和高清图
                % jpg_file=['seizure_plot' timestamp '.jpg'];
                % svg_file=['seizure_plot' timestamp '.svg'];
                % exportgraphics(fig_seizure, jpg_file, 'Resolution', 300); % 保存为300 DPI的JPEG图片，适合出版或打印
                % print(gcf, 'my_plot.emf', '-dmeta'); % 注：-dmeta 在Windows上默认使用Painters渲染器，输出纯矢量
disp('5. output finish!');

%% 6.检查spike detection结果
% =============================================================================================
% || 打开eeglab（已经打开则忽略）                                                               ||
% || File --> load existing dataset，右下角选择All Files--> 选择EEG_*.mat并打开(已打开则忽略)    ||
% || 修改代码中的txt文件名，运行代码加载                                                                ||
% || plot-->scroll查看spike是否准确标记                                                         ||
% ==============================================================================================
%  -----------------填写存储spike的txt文件名--------------///////////
event_table = readtable('LLspike20261209_233245.txt'); % <<< 修改此处：LLspike*.txt文件名（点击txt文件，可用ctrl+c复制文件名）
%-------------------------------------------------------///////////
if isempty(event_table)
    warning('no spike in txt file!');
end
%------------
trigger_events = find(strcmp({EEG.event.type}, 'trigger_onset'));% 找到所有类型为 'trigger_onset' 的事件索引
if ~isempty(trigger_events)
    EEG = pop_editeventvals(EEG, 'delete', trigger_events);% 根据索引删除trigger_onset
end
bad_events = find(strcmp({EEG.event.type}, 'spike'));% 找到所有类型为 'spike' 的事件索引
if ~isempty(bad_events)
    EEG = pop_editeventvals(EEG, 'delete', bad_events);% 如果已经存在spike，根据索引删除
end
new_types = event_table.Var1;          % 如果不存在，加载
new_latencies_sec = event_table.Var2;  %latency单位是s
new_value = event_table.Var3;          %spk_value
new_latencies_samples = round(new_latencies_sec * EEG.srate);%将秒转换为采样点索引
n_current_events = length(EEG.event);  % 获取当前事件总数
for i = 1:length(new_latencies_samples)% 将新事件追加到 EEG.event 结构体末尾
    EEG.event(n_current_events + i).type = new_types{i};
    EEG.event(n_current_events + i).latency = new_latencies_samples(i);
    EEG.event(n_current_events + i).latency_sec = new_latencies_sec(i);
    EEG.event(n_current_events + i).value = new_value(i);
end
EEG = eeg_checkset(EEG, 'eventconsistency');% 检查并更新数据集，使改动生效
[ALLEEG, EEG, CURRENTSET] = eeg_store(ALLEEG, EEG, CURRENTSET);
eeglab redraw;
EEG_suffix=[EEG.setname 'e'];
save_EEG_name=['EEG_' EEG_suffix '.mat'];
save(save_EEG_name,'EEG'); %保存EEG结构
disp('spike events loaded!');
%tada

%% 补充（视情况运行）：测试用语句。查看判断某个时间点是否spike的详细依据
% ================================================================================
% || 手动输入想要显示的时间点（1个）                                                ||
% || 运行代码                                                                     ||
% || 结果解读：                                                                   ||
% ||    弹出的窗口中，显示该时间点判定是否spike的依据详情                            ||
% ||    上图：该点为中心，20ms窗宽的信号；中图：本次运行的阈值；下图：是否spike判定结果 ||
% || 注：                                                                         ||
% ||    弹出的窗口中，鼠标点击曲线上的点，可以显示具体时间和幅值，方便调整时间点输入     ||
% ================================================================================
% ------------------手动输入想要显示的时间点----------------------/////////////
point_time =58.947; % <<< 修改此处：具体时间点（1个）
%---------------------------------------------------------------/////////////
    % % ===== Xbase 三列：中位数 ± 6×稳健标准差（1.4826*MAD）=====
    % colNames = {'L','d_eeg','slp_all'};
    % fprintf('\n%-10s %14s %14s %14s %14s\n', ...
    %     'feature','median','robustStd','med-6rStd','med+6rStd');
    % for c = 1:3
    %     x  = Xbase(:,c);
    %     x  = x(isfinite(x));
    %     med = median(x);
    %     rsd = 1.4826 * mad(x, 0);
    %     fprintf('%-10s %14.6g %14.6g %14.6g %14.6g\n', ...
    %         colNames{c}, med, rsd, med-6*rsd, med+6*rsd);
    % end

    Xbase_disp(Xbase);

point_no=point_time*sfx;
t_abs = (point_no-nhf : point_no+nhf-1) / sfx;   % 秒
% ------- 画图 ----------
figure; tiledlayout(3,1, 'TileSpacing','compact');
% ---- 上图：原始数据 ----
ax1 = nexttile;
seg1 = d_eeg(point_no-nhf : point_no+nhf-1);
plot(t_abs, seg1);
title(sprintf('Raw data: @ %.3f s | amp=%.2f, L=%.2f, slp=%.2f, d=%.2f,',...
               point_time, d_eeg(point_no), L(point_no), slp_all(point_no), d(point_no)));
xlabel('Time from recording start (s)');
ylabel('Amplitude');
grid on;
% ---- 中间：阈值文本 ----
nexttile;
axis off;
txt = sprintf('thrD =  %.4g', thrD);
text(0.5, 0.5, txt, 'HorizontalAlignment','center', 'VerticalAlignment','middle', 'FontSize',11, 'Units','normalized', 'Interpreter','none');
axis([0 1 0 1]);
% ---- 下图：peak merge 标记 ----
nexttile;
seg2 =  is_pk_merged(point_no-nhf : point_no+nhf-1);
plot(t_abs, seg2);
title('peak merge: 2 remain peak; 1 deleted; 0 not peak');
xlabel('Time from recording start (s)');
ylabel('Amplitude');
grid on;
% ---- 开启数据光标：悬停/点击显示时间 ----
dcm = datacursormode(gcf);
set(dcm, 'Enable', 'on', 'UpdateFcn', @tipTime);


function Xbase_disp(Xbase)
% ===== Xbase 三列：中位数 ± 6×稳健标准差（1.4826*MAD）=====
    colNames = {'L','d_eeg','slp_all'};
    fprintf('\n%-10s %14s %14s %14s %14s\n', ...
        'feature','median','robustStd','med-6rStd','med+6rStd');
    for c = 1:3
        x  = Xbase(:,c);
        x  = x(isfinite(x));
        med = median(x);
        rsd = 1.4826 * mad(x, 0);
        fprintf('%-10s %14.6g %14.6g %14.6g %14.6g\n', ...
            colNames{c}, med, rsd, med-6*rsd, med+6*rsd);
    end
end

% ---- 局部函数：datatip 显示内容（必须放在脚本最末尾） ----
function txt = tipTime(~, evt)
    pos = evt.Position;
    t_sec = pos(1);
    txt = {sprintf('%.3f s', t_sec), ...
           sprintf('%.2f', pos(2))};
end