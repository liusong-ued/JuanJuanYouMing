<h1 align="center">卷卷有名</h1>
<p align="center"><strong>一次命名，井然有序</strong></p>
<p align="center">在访达中框选文件，拖动调整编号，再单独改好封面和其他例外项。</p>
<p align="center"><a href="https://github.com/liusong-ued/JuanJuanYouMing/releases/download/v2.9.12/JuanJuanYouMing-2.9.12-macOS-arm64.dmg"><strong>下载 Mac 版（DMG）</strong></a>　·　<a href="https://github.com/liusong-ued/JuanJuanYouMing/releases/tag/v2.9.12">ZIP 与校验文件</a></p>
<p align="center">v2.9.12　·　Apple 芯片（M 系列）　·　macOS 15.0 及以上</p>

## 功能演示 · 34 秒

<table>
<tr>
<td width="50%" align="center"><img src="https://github.com/user-attachments/assets/6c9b8b1f-ff2e-4e7a-92ff-c3cfbeac6c24" alt="文件还在逐个改名？Mac 批量重命名，一秒搞定" width="100%"></td>
<td width="50%" align="center">

https://github.com/user-attachments/assets/b92527bf-6b86-4870-9bbc-333e4ba3ba16

</td>
</tr>
</table>

## 功能一览

<p align="center">
<img src="poster-1.png" alt="卷卷有名主界面" width="48%">
<img src="poster-2.png" alt="批量查找替换文件名，支持拖拽重排" width="48%"><br>
<img src="poster-3.png" alt="先批量生成文件名，再单独微调" width="48%">
<img src="poster-4.png" alt="访达鼠标框选排序，所见即所得" width="48%">
</p>

## 安装

从 Releases 下载以 `.dmg` 结尾的安装包，打开后把「卷卷有名」拖进「应用程序」。如果选择 ZIP，解压后将应用移到「应用程序」即可。两种格式任选一种。

2.9.12 使用本地临时签名，尚未通过 Apple 公证。macOS 可能拦截首次打开。请确认下载来源，参阅 [Apple 关于安全打开应用的说明](https://support.apple.com/zh-cn/102445)。

## 第一次使用

1. 打开「卷卷有名」，允许应用通过「自动化」访问访达，以便读取选中的文件。
2. 在访达的图标、列表、分栏或画廊视图中，选中同一文件夹内的文件或文件夹。应用运行时，默认可按 ⌘R 唤起窗口。
3. 默认从 1 开始编号。可以输入前后缀、切换升降序，或查找并替换文件名中的文字。
4. 核对预览。拖动左侧六个点可调整顺序，点击右侧输入框可为某一项单独取名。
5. 确认后点击「重命名」。窗口会保持打开，回到访达选中下一批就可以继续。

例如整理 9 张旅行照片时，在规则框中输入 `0{升序}`，再将第一张改为 `01_封面.JPG`，最后一张改为 `09_路线.JPG`。中间 7 张仍按顺序编号。

## 使用提示

- 出现「拖拽文件排序」时，预览保留访达返回的顺序，拖动六个点即可调整。访达自动排序可能影响改名后的显示位置。
- 右上角可以修改快捷键。如果 ⌘R 与其他应用冲突，可以改用其他组合。
- 扩展名也可以编辑。更改扩展名不会转换文件格式。

## 项目源码

[浏览 Swift 源码](Sources/) · [下载 v2.9.12 源码包](https://github.com/liusong-ued/JuanJuanYouMing/releases/download/v2.9.12/JuanJuanYouMing-2.9.12-source.zip) · [构建说明](BUILD.md)

解压后在项目目录运行 `bash build.sh`，生成的应用位于 `build/卷卷有名.app`。

## 反馈

请发邮件至 liusong.ued@foxmail.com，附上 macOS 版本、应用版本和复现步骤。截图前请遮挡私人文件名。
