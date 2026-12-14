# ephys_seizure

本地 MATLAB Project，2–3 人协作（后续接入 Git）。

## 环境
- MATLAB R2024b
- 'E:\Ephys\code\LWQ\LWQ_myfun'
- 'E:\Ephys\code\LWQ\eeglab-develop'
- 'E:\Ephys\code\LWQ\TDTMatlabSDK\TDTSDK'
## 首次打开
1. 打开 ephys_seizure.prj
2. 确认 Project Path 含 src、src/app、tests
3. runtests('tests') 验证

## 目录
src/      核心代码（+ephys、+io、app）
tests/    单元测试
data/     本地数据（不入库）
docs/     文档


## 第三方依赖（需本地安装）
本项目依赖以下工具包，需自行下载/放置，并在 `E:\Ephys\code\LWQ` 路径：
- EEGLAB
- TDTMatlabSDK (TDTSDK)
- Open Ephys MATLAB tools