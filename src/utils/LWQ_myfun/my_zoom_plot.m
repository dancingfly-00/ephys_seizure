function my_zoom_plot(x,EEG,time_points)
%---------------------------------------------------------------/////////////
% 可选：底部子图每行显示数量（2 或 3），若留空则自动选择: n_cols = 2;n_cols = 3;  % 手动指定每行显示 2 个或 3 个
%x = EEG.data(seizure_ch,:);
sfx=EEG.srate;
total_len = length(x);
total_dur = total_len / sfx;
n = length(time_points);
if n < 5 || n > 8
    warning('时间点数量为 %d，建议 5~8 个以便于观察', n);
end
% --- 自动或手动设置每行子图个数 ---
if ~exist('n_cols', 'var') || isempty(n_cols)
    if n <= 6
        n_cols = 2;   % 5~6 个时间点时用 2 列
    else
        n_cols = 3;   % 7~8 个时间点时用 3 列
    end
end

n_rows = ceil(n / n_cols);          % 底部子图行数
total_rows = n_rows + 1;            % 顶部 + 底部行数
% --- 窗口参数 ---
half_win = 1.5;                     % 半窗宽（秒）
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
% == 创建图像（显式获得句柄）
% 使用 tiledlayout 创建总行数 × 列数网格
fig_zoom = figure('Position', [100, 100, 1000, 800], ...
             'Name', 'EEG Segments', 'NumberTitle', 'on');
tiledlayout(fig_zoom, total_rows, n_cols, 'TileSpacing', 'compact', 'Padding', 'compact');
% ---------- 顶部：完整信号 + 标记（跨所有列） ----------
nexttile(1, [1, n_cols]);   % 占第一行所有列
t_sec = (0 : total_len - 1) / sfx;
plot(t_sec, x, 'b-', 'LineWidth', 0.8);
hold on;
for i = 1:n
    xline(time_points(i), '--r', 'LineWidth', 1.5, 'Alpha', 0.7);
end
hold off;
xlim([0, total_dur]);
% 顶部纵轴采用自动缩放（不强制统一）
ylabel('Amplitude');
title('完整信号及标记的时间点 (红色虚线)');
grid on;
legend('Signal', 'Marked points', 'Location', 'northwest');
% ---------- 底部：各时间点窗口（按行填充） ----------
for i = 1:n
    nexttile;   % 按行优先填充
    plot(win_time{i}, win_data{i}, 'b-', 'LineWidth', 1.2);
    xlim([-half_win, half_win]);      % 统一横轴
    ylim(ylim_common);                % 统一纵轴（底部所有子图一致）
    grid on;
    xlabel('Time (s)');
    ylabel('Amplitude');
    title(sprintf('t = %.3f s', time_points(i)));
end
% 全局标题
sgtitle('EEG segments (3s windows) with unified y-axis', 'FontSize', 12);
% 强制刷新并激活窗口（解决任务栏缩略图打不开的问题）
drawnow;
figure(fig_zoom);


jpg_file=['zoom_plot' '.jpg'];
svg_file=['zoom_plot' '.svg'];
% 使用 exportgraphics（MATLAB R2020a+ 推荐）
% try
exportgraphics(fig_zoom, jpg_file, 'Resolution', 300);
print(gcf, 'my_plot.emf', '-dmeta'); 
saveas(fig_zoom, svg_file);
fprintf('保存完成。\n');
%end
%disp('11. output finish!');


