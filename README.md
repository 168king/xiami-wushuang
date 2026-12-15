# 蝦咪無雙（Xiami Wushuang）

Godot 4.8 製作的武俠 ARPG 網頁遊戲，手機直式（9:16）可直接遊玩。
玩法融合《天下無雙》風格的五行連招與 GhostM（搞鬼M）風格的妖怪養成系統，圖像與名稱皆為原創。

**線上遊玩**：https://168king.github.io/xiami-wushuang/

## 玩法概要

- 四大職業：劍宗（快劍連擊）、戟門（重擊冰雪）、詭流（遠距狙殺）、幻道（咒術範圍）
- 五行相生連招：招式依五行鏈組合，輕重相生與相剋追加傷害，熟練度升級奧義
- 帝釋天城主城：馬伕傳送、鐵匠鍛造/鑲嵌/解封、藥師補給、招式師傅、小師妹引導
- 裝備系統：7 部位、套裝、血珀鑲嵌、封印裝備與鬼氣詞條、鍛造 +1~+7（鎮魂保護符）
- GhostM 融合系統：
  - 妖怪牌與魔物圖鑑（星級刻印＋區域羈絆）
  - 吸魂、六魂育成、鬼化爆發
  - 降靈系統（寶石召靈、碎片合成升星、鬼神協戰技）
  - 靈物夥伴（飛撿、自動賣裝、主動輔助技）
  - 無限魔窟（爬塔 Endgame、每日掃蕩）
- AUTO 掛機、任務自動尋路、存檔碼匯出入、離線收益

## 操作

- 手機：左下浮動搖桿移動，右下攻擊與技能格，點怪鎖定，點殘血妖怪封印
- 鍵盤：WASD 移動、J/空白攻擊、1–6 技能、L 奧義、G 鬼化、V 降靈、Z AUTO、Tab 切換鎖定、Q 回血丹、R 回城符、Esc 關面板

## 本機建置

需要 Godot 4.8（stable）與對應匯出模板。Binary 資產以 base64 文字存放（見下），先還原：

```sh
python3 tools/decode_assets.py
godot --headless --path . --import
godot --headless --path . --export-release "Web" build/web/index.html
```

或直接用 Godot 編輯器開啟 `project.godot` 後按 F5 執行。

## 關於資產格式

本倉庫透過只支援 UTF-8 文字推送的連接器上傳，因此 WebP/JPG/PNG/TTF 資產以 `*.b64` base64 文字存放；執行 `tools/decode_assets.py`（CI 會自動執行）即可還原原始檔案。

## 授權與致謝

- 程式碼：MIT（見 `LICENSE`）
- 遊戲圖像：AI 生成原創圖
- 特效素材：Kenney Particle Pack（CC0）、SpriteMancer Free VFX（見 `assets/vfx/LICENSES.txt`）
- 字型：LXGW WenKai TC（霞鶩文楷 TC，SIL Open Font License 1.1），本倉庫為子集化版本
- 引擎：Godot Engine（MIT）
