# ThreeView 三视图轮廓重建

此命令行工具与 ZanCAD 的 `THREEVIEW` 命令共用 `src/core/ThreeView.zan`。独立工具只输出无颜色的三角网格 OBJ。需要顶点颜色、撤销与图纸保存时，参见[三视图建模指南](../../docs/ThreeView.md)。

## 编译和运行

在仓库根目录使用 PowerShell 和相邻的 zan-lang SDK 运行以下命令。

```powershell
& ../zan-lang/build/zanc.exe tools/ThreeView/ThreeView.zan src/core --auto-stdlib -Os -o ThreeView.exe
./ThreeView.exe assets/examples/threeview/front.png assets/examples/threeview/side.png assets/examples/threeview/back.png sample.obj 160 144
```

依次输入正面、朝左侧面、背面三张透明底 PNG 和新的 `.obj` 输出路径。最后两个参数可以省略。独立工具默认高度为 160 毫米，竖向采样 240 层。高度范围为 1 至 10000 毫米，层数范围为 48 至 512。输出坐标为毫米，Z 朝上，网格底部和顶部对齐至 0 和目标高度。已有文件不会被覆盖。

程序以 alpha 128 为前景边界，将三个视角按前景高度和水平中心对齐，自动翻转背面。轮廓求交后进行六邻域平滑，使用 Surface Nets 提取网格。体素数量上限为 1600 万，顶点数量上限为 35 万。细线和接触处可能出现断裂或非流形边。请在打印前检查拓扑。

可选回归测试依赖 Python 和 Pillow，在仓库根目录运行 `python tools/ThreeView/test_threeview.py ./ThreeView.exe`。
