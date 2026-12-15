function my_spk_plot(spk_counts,seizure_threshold,stim_intervals,seizure_intervals,min_duration,ann_text)

% 4.2. 绘图spike frequency和seizure interval结果
% ------------------ 绘图 ------------------
disp('plot spike detection result:');
fig_seizure = figure('Name', 'Spike Frequency and Seizure Intervals','NumberTitle', 'on', 'Position', [100, 100, 1200, 600]);
ax = gca;                                % 获取当前坐标轴句柄
hold(ax, 'on');                          % 显式保持叠加绘制
N = length(spk_counts);                  % 定义数据长度
% 1) 绘制原始曲线
plot(1:length(spk_counts), spk_counts, 'b-', 'LineWidth', 1.5);
% 2) 绘制阈值线
yline(seizure_threshold, '--', 'Threshold', ...
    'Color', [1 0 0], 'LineWidth', 1.5, ...
    'FontSize', 12, 'FontWeight', 'bold', ...
    'LabelHorizontalAlignment', 'right');
% 获取坐标轴范围（供填充和文字定位使用）
y_lim = ylim(ax);
x_lim = xlim(ax);   % 初始范围可能随着绘图自动调整，但之后我们不再改变
% 3) 绘制刺激时间段标识（浅绿色背景）—— 放在 curve 之后，保证高度正确

stim_colors = [0.5, 0.9, 0.5];  % 浅绿色
for i = 1:size(stim_intervals, 1)
    x_fill = [stim_intervals(i,1), stim_intervals(i,2), stim_intervals(i,2), stim_intervals(i,1)];
    y_fill = [y_lim(1), y_lim(1), y_lim(2), y_lim(2)];
    fill(x_fill, y_fill, stim_colors, 'FaceAlpha', 0.25, 'EdgeColor', 'none');
    % 刺激起点红线
    xline(ax, stim_intervals(i,1), 'r--', 'LineWidth', 1.5);
    % 文字放在虚线中间高度
    y_mid = y_lim(1) + 0.5*(y_lim(2)-y_lim(1));   % y 轴 50% 处
    text(ax, stim_intervals(i,1), y_mid, 'stimulation', ...
        'Color', 'r', 'FontSize', 12, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle');
end
% 4) 绘制癫痫区间（红色）--高亮符合条件的区间（填充背景）
for i = 1:size(seizure_intervals,1)
    x = [seizure_intervals(i,1), seizure_intervals(i,2), seizure_intervals(i,2), seizure_intervals(i,1)];
    y = [y_lim(1), y_lim(1), y_lim(2), y_lim(2)];
    fill(ax, x, y, 'r', 'FaceAlpha', 0.2, 'EdgeColor', 'none');
    %区间标号
%    text(ax, mean([seizure_intervals(i,1), seizure_intervals(i,2)]),y_lim(2)*0.95,sprintf('%d',i),'HorizontalAlignment','center','FontWeight','bold','Color','r');
end
hold(ax, 'off');
% 5) 添加坐标轴标签
xlabel(ax, 'time (s)');
ylabel(ax, 'spike per second');
title(ax, 'Spike frequency dynamics and seizure period');
grid(ax, 'on');

% ===================== 关键修改：固定横轴 =====================
xlim(ax, [1, N]);                        % <<< 修改：横轴严格等于数据长度
set(ax, 'XLimMode', 'manual');           % <<< 修改：防止后续自动缩放
%=============================================================
% ------------------ 在图中显示检测结果 ------------------
info_text = sprintf('%d seizure intervals (>=%d Hz, >= %d s)', ...% 第一行：统计信息
    size(seizure_intervals,1), seizure_threshold, min_duration);
%(下面for循环的3行，用于显示每个seizure interval的详细信息)
% for i = 1:size(seizure_intervals,1)% 后续每一行：各区间
%     info_text = sprintf('%s\n%d: %d-%d s (%d s)', info_text, i, seizure_intervals(i,1), seizure_intervals(i,2), seizure_intervals(i,3));
% end
x_lim = xlim;% 获取坐标轴范围
y_lim = ylim;
%首先，使用 text 函数在指定位置创建文字
x_text = x_lim(1) + 0.02 * (x_lim(2) - x_lim(1));% 位置定义在坐标轴的数据空间中
y_text = y_lim(2) - 0.02 * (y_lim(2) - y_lim(1));
hText = text(ax, x_text, y_text, info_text, ...% 创建 text 对象，先不设置背景色
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', 'FontSize', 12, 'FontName', 'Arial', 'Margin', 6, 'BackgroundColor', 'none', ...      % 关键：文字本身背景透明
    'EdgeColor', 'none');               % 关键：文字本身无边框
%然后，在文字下方创建一个半透明的矩形 (patch) 作为背景
text_extent = get(hText, 'Extent');% 获取 text 对象的范围，单位是数据坐标
patch(ax, [text_extent(1), text_extent(1)+text_extent(3), ...% 基于 text 的范围创建 patch
                text_extent(1)+text_extent(3), text_extent(1)], [text_extent(2), text_extent(2), text_extent(2)+text_extent(4), text_extent(2)+text_extent(4)], ...
               'w', 'FaceAlpha', 0.6,  'EdgeColor', 'k','LineWidth', 0.5);  % 背景颜色（白色）;【关键】设置透明度;边框颜色;边框宽度
uistack(hText, 'top');% 最后，确保文字显示在矩形之上
ext=text_extent;% 显示annotation
x_ann=ext(1);
y_ann = ext(2) + ext(4) + 0.02 * (y_lim(2) - y_lim(1));  % 顶部 + 小偏移
text(ax, x_ann, y_ann, ann_text, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...  % 使文本从该点向上绘制
    'BackgroundColor', 'w', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold','Color', 'k');

% 4) 保存seizure图像（使用句柄 fig_seizure）
% 保存矢量图和高清图
timestamp=datestr(now,'HHMMSS');
% jpg_file='seizure_plot.jpg';
% svg_file='seizure_plot.svg';
jpg_file=['seizure_plot' timestamp '.jpg'];
svg_file=['seizure_plot' timestamp '.svg'];
exportgraphics(fig_seizure, jpg_file, 'Resolution', 300); % 保存为300 DPI的JPEG图片，适合出版或打印
print(gcf, 'my_plot.emf', '-dmeta'); % 注：-dmeta 在Windows上默认使用Painters渲染器，输出纯矢量
end