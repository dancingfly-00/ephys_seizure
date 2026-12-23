function my_zoom_plot(x,EEG,time_points, varargin)

%MY_ZOOM_PLOT  绘制完整 EEG 信号及指定时间窗口
%
%   my_zoom_plot(x, EEG, time_points)
%   my_zoom_plot(x, EEG, time_points, 'stimu_begin', stimu_begin)
%
%   顶部显示完整信号，红色虚线标记 time_points；底部为每个
%   time_points 前后各 1.5 s 的放大窗口。若指定 stimu_begin，
%   顶部还会绘制黄色点划线及倒三角刺激标记。
%
%   输入参数：
%       d_eeg       - 一维信号向量，长度应与 EEG.srate 对应
%       EEG         - EEG 结构体，当前使用 EEG.srate 作为采样率（Hz）
%       time_points - 时间点向量，单位为秒
%
%   可选名值对参数：
%       'stimu_begin' - 刺激事件时间向量，单位为秒，默认 []
%                       默认或传入 [] 时不绘制刺激标记
%
%   示例：
%       my_zoom_plot(d_eeg, EEG, [100 200 300 400 500 600]);
%
%       my_zoom_plot(d_eeg, EEG, [100 200 300 400 500 600], ...
%           'stimu_begin', [1500 2500]);
%
%   说明：
%       stimu_begin 按秒解释；如果实际是采样点，应先除以 EEG.srate。
%       图像保存为 zoom_plot.jpg、my_plot.emf 和 zoom_plot.svg。
%
%   另请参阅：INPUTPARSER, XLINE, TILEDLAYOUT, EXPORTGRAPHICS

%---------------------------------------------------------------/////////////
% ---------- 0. 参数解析 ----------
    p = inputParser;
    addParameter(p, 'stim_begin', []);      % 默认空：不画刺激
    parse(p, varargin{:});
    opt = p.Results;
    stim_begin = opt.stim_begin(:)';
    if ~isnumeric(stim_begin) || any(~isfinite(stim_begin))
        error('my_zoom_plot:badStimu', ...
              'stimu_begin 必须是有限数值组成的时间向量（秒）。');
    end

% ---------- 1. 绘图 -------------
sfx = EEG.srate;
total_len = length(x);
total_dur = total_len / sfx;
n = length(time_points);

if n < 5 || n > 8
    warning('时间点数量为 %d，建议 5~8 个以便于观察', n);
end

% --- 自动或手动设置每行子图个数 ---
if ~exist('n_cols', 'var') || isempty(n_cols)
    if n <= 6
        n_cols = 2;
    else
        n_cols = 3;
    end
end

n_rows = ceil(n / n_cols);
total_rows = n_rows + 1;

% --- 窗口参数 ---
half_win = 1.5;
half_pts = round(half_win * sfx);

% --- 提取窗口数据并记录全局幅值 ---
win_data = cell(1, n);
win_time = cell(1, n);
all_vals = [];

for i = 1:n
    center_sec = time_points(i);
    center_idx = round(center_sec * sfx) + 1;
    start_idx = max(1, center_idx - half_pts);
    end_idx   = min(total_len, center_idx + half_pts);

    segment = x(start_idx : end_idx);
    win_data{i} = segment;
    t_rel = ((start_idx : end_idx) - center_idx) / sfx;
    win_time{i} = t_rel;
    all_vals = [all_vals, segment];
end

% --- 统一纵轴范围（底部子图用）---
ymin = min(all_vals);
ymax = max(all_vals);
ymargin = (ymax - ymin) * 0.05;
ylim_common = [ymin - ymargin, ymax + ymargin];

% == 创建图像 ==
fig_zoom = figure('Position', [100, 100, 1000, 800], ...
             'Name', 'EEG Segments', 'NumberTitle', 'on');
tiledlayout(fig_zoom, total_rows, n_cols, ...
    'TileSpacing', 'compact', 'Padding', 'compact');

% ---------- 顶部：完整信号 + 标记 ----------
nexttile(1, [1, n_cols]);
t_sec = (0 : total_len - 1) / sfx;

h_signal = plot(t_sec, x, 'b-', 'LineWidth', 0.8);
hold on;

% time_points：红色虚线
if ~isempty(time_points)
    xline(time_points, '--r', 'LineWidth', 1.5, 'Alpha', 0.7);
end

% stimu_begin：仅当显式传入才画（黄色点划线 + 倒三角）
if ~isempty(stim_begin)
    xline(stim_begin, '-.', ...
        'Color', [0.95 0.75 0.05], ...
        'LineWidth', 1.8, ...
        'Alpha', 0.9);

    y_lim = ylim;
    y_tri = y_lim(2) - 0.03 * (y_lim(2) - y_lim(1));

    scatter(stim_begin, ...
        repmat(y_tri, 1, length(stim_begin)), ...
        45, [0.95 0.75 0.05], 'v', 'filled', ...
        'Clipping', 'off');
end

hold off;
xlim([0, total_dur]);
ylabel('Amplitude');
title('entire signal and marked timepoints');
%title('完整信号及标记的时间点 (红虚线=time points；黄点划线=刺激)');
grid on;

% ---------- 底部：各时间点窗口 ----------
for i = 1:n
    nexttile;
    plot(win_time{i}, win_data{i}, 'b-', 'LineWidth', 1.2);
    xlim([-half_win, half_win]);
    ylim(ylim_common);
    grid on;
    xlabel('Time (s)');
    ylabel('Amplitude');
    title(sprintf('t = %.3f s', time_points(i)));
end

sgtitle('EEG segments (3s windows) ', 'FontSize', 12);
drawnow;
figure(fig_zoom);

jpg_file = ['zoom_plot' '.jpg'];
svg_file = ['zoom_plot' '.svg'];

exportgraphics(fig_zoom, jpg_file, 'Resolution', 300);
print(gcf, 'my_plot.emf', '-dmeta');
saveas(fig_zoom, svg_file);

fprintf('保存完成。\n');
end
