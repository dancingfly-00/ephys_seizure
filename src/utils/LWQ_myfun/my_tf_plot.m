function my_tf_plot(x,EEG)
%% 绘制频率分布图
sfx=EEG.srate;
[pxx, f] = pwelch(x, hamming(round(sfx*2)), [], [], sfx);% 使用 pwelch 计算功率谱密度
figure;
plot(f, 10*log10(pxx), 'b', 'LineWidth', 1.5);
xlim([0 500]); % 覆盖50Hz，100Hz和140Hz
xlabel('频率 (Hz)');
ylabel('功率谱密度 (dB)');
title(sprintf('频率分布图 (%.1f-%.1f 秒)', 1, EEG.times(end)));
grid on;

% 绘制时频图；生成原始数据和时频图（关注0-300Hz）对比，每30min一张图；以及完整原始数据和时频图对比。
% 每30min一张 + 固定色标 + 总览图
% x = double(EEG.data);
x(~isfinite(x)) = 0;
N = numel(x);
% 参数
win_sec   = 0.5;
overlap   = 0.9;
nfft      = 2^nextpow2(round(win_sec*sfx));
f_band    = [0 300];
seg_min   = 30;
seg_len   = round(seg_min*60*sfx);
n_seg     = ceil(N / seg_len);
win   = round(win_sec * sfx);
nover = round(win * overlap);

% 原始数据固定纵轴范围（全局 min/max）
y_lim_raw = [min(x), max(x)];
fprintf('原始数据固定纵轴范围: [%.4g, %.4g]\n', y_lim_raw(1), y_lim_raw(2));
% ===== 第一遍：逐段计算并缓存 =====
S = struct('k',{},'t0',{},'t1',{},'T',{},'F',{},'P',{});
for k = 1:n_seg
    i1 = (k-1)*seg_len + 1;
    i2 = min(k*seg_len, N);
    if i2 - i1 + 1 < win
        warning('第 %d 段太短，跳过。', k);
        continue;
    end
    x_seg = x(i1:i2);
    t0 = (i1-1)/sfx;
    t1 = (i2-1)/sfx;

    [~, F, T, P] = spectrogram(x_seg, hamming(win), nover, nfft, sfx, 'psd');
    P_dB = 10*log10(P + eps);

    idx = F >= f_band(1) & F <= f_band(2);
    S(end+1) = struct('k',k,'t0',t0,'t1',t1, ...
                      'T',T+t0,'F',F(idx),'P',P_dB(idx,:));
    fprintf('段 %d/%d 计算完成 (%.0f–%.0f min)\n', k, n_seg, t0/60, t1/60);
end

% ===== 全局固定色标 =====
allP = cell2mat(arrayfun(@(s) s.P(:), S, 'UniformOutput', false)');
clim_range = prctile(allP, [1 99]);      % 全局 1–99 分位，跨段可比
fprintf('全局色标: [%.2f, %.2f] dB\n', clim_range(1), clim_range(2));

% ===== 总览缩略图：所有段拼一张 =====
% 对每段在时间方向降采样，拼成 [频率 × 总时间] 矩阵
max_cols_per_seg = 600;             % 每段缩略图最多 600 列，控制总宽

P_all2 = []; T_all2 = [];
for ii = 1:numel(S)
    s = S(ii);
    P_all2 = [P_all2, s.P];
    T_all2 = [T_all2, s.T];
end

figure('Position',[60 60 1400 500]);
imagesc(T_all2/60, S(1).F, P_all2);   % 横轴用分钟
axis xy; ylim(f_band);
xlabel('时间 (min)'); ylabel('频率 (Hz)');
title(sprintf('总览时频图 %.0f–%.0f Hz（全部 %d 段拼合）', ...
      f_band(1), f_band(2), numel(S)));
cb = colorbar; ylabel(cb, '功率谱密度 (dB/Hz)');
colormap('jet');
clim(clim_range);                        % 与分段图一致
saveas(gcf, 'TF_overview.png');

% ===== 原始数据 + 时频图 上下布局（逐段，绘图区等宽） =====
for ii = 1:numel(S)
    s = S(ii);
    i1 = (s.k-1)*seg_len + 1;
    i2 = min(s.k*seg_len, N);
    x_seg = x(i1:i2);
    t_seg = ((i1:i2)-1) / sfx;

    fig = figure('Position',[80 80 1200 700]);
    tl = tiledlayout(fig, 2, 1, 'TileSpacing','compact', 'Padding','compact');

    % ---- 上：原始数据 ----
    ax1 = nexttile(tl);
    plot(ax1, t_seg, x_seg, 'k', 'LineWidth', 0.3);
    xlim(ax1, [t_seg(1) t_seg(end)]);
    ylim(ax1, y_lim_raw);
    xlabel(ax1, '时间 (s)'); ylabel(ax1, '幅值');
    title(ax1, sprintf('原始数据 | 第 %d/%d 段 (%.0f–%.0f min)', ...
          s.k, n_seg, s.t0/60, s.t1/60));
    box(ax1, 'off');

    % ---- 下：时频图 ----
    ax2 = nexttile(tl);
    imagesc(ax2, s.T, s.F, s.P);
    axis(ax2, 'xy'); ylim(ax2, f_band);
    xlim(ax2, [t_seg(1) t_seg(end)]);          % 强制与上图相同
    xlabel(ax2, '时间 (s)'); ylabel(ax2, '频率 (Hz)');
    title(ax2, sprintf('时频图 %.0f–%.0f Hz', f_band(1), f_band(2)));
    colormap(ax2, 'jet');
    clim(ax2, clim_range);

    % colorbar 放在布局外部，不挤占绘图区宽度
    cb = colorbar(ax2);
    cb.Layout.Tile = 'east';
    ylabel(cb, '功率谱密度 (dB/Hz)');

    % 强制两图绘图区左右边界一致
    linkaxes([ax1 ax2], 'x');
    % ax1.XAxis.Visible = 'off';                 % 上图隐藏 x 刻度，避免重复

    saveas(fig, sprintf('RawTF_%02d_%.0f-%.0fmin.png', s.k, s.t0/60, s.t1/60));
    drawnow;
end

% ===== 全数据总览：原始数据 + 时频图（绘图区等宽） =====
P_all2 = []; T_all2 = [];
for ii = 1:numel(S)
    s = S(ii);
    P_all2 = [P_all2, s.P];
    T_all2 = [T_all2, s.T];
end

fig = figure('Position',[60 60 1400 700]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing','compact', 'Padding','compact');

% ---- 上：原始数据总览 ----
ax1 = nexttile(tl);
max_pts = 2e6;
step_x = max(1, ceil(N / max_pts));
x_lp = lowpass(x, 0.4*sfx/step_x, sfx); 
idx = 1:step_x:N;
t_full = (idx-1)/sfx;
plot(ax1, t_full/60, x_lp(idx), 'k', 'LineWidth', 0.2);
xlim(ax1, [0 (N-1)/sfx/60]);
ylim(ax1, y_lim_raw); 
xlabel(ax1, '时间 (min)'); ylabel(ax1, '幅值');
title(ax1, sprintf('原始数据总览（%.0f–%.0f Hz 分析频段）', f_band(1), f_band(2)));
box(ax1, 'off');
            
% ---- 下：总览时频图 ----
ax2 = nexttile(tl);
imagesc(ax2, T_all2/60, S(1).F, P_all2);
axis(ax2, 'xy'); ylim(ax2, f_band);
xlim(ax2, [0, max((N-1)/sfx, T_all2(end))/60]);
xlabel(ax2, '时间 (min)'); ylabel(ax2, '频率 (Hz)');
title(ax2, sprintf('总览时频图 %.0f–%.0f Hz（全部 %d 段拼合）', ...
      f_band(1), f_band(2), numel(S)));
colormap(ax2, 'jet');
clim(ax2, clim_range);
cb = colorbar(ax2);
cb.Layout.Tile = 'east';
ylabel(cb, '功率谱密度 (dB/Hz)');
linkaxes([ax1 ax2], 'x');

saveas(fig, 'RawTF_overview.png');