# Janabi

A pixel character that lives above your macOS Dock and helps you review Japanese vocabulary. Every so often, it pauses and pops up a flashcard showing **Japanese → reading → Chinese meaning**.

> The name **Janabi** comes from combining *Japanese* and *manabi* (学び, “learning”).

---

## How to Run

### 1. Install Xcode Command Line Tools (if not yet installed)
```bash
xcode-select --install
```

### 2. Go into the project folder
```bash
cd Janabi
```

### 3. Run
```bash
swift run
```

The first run compiles (~30 seconds). After that, it’s much faster. The character will appear above the Dock.

---

## Features

- A pixel character walks left and right along the bottom of the screen, flipping when hitting edges  
- Every 20–35 seconds, it stops and shows a flashcard (Japanese + reading + meaning), which disappears after 7 seconds  
- Click the character → instantly show a flashcard  
- Click the flashcard → dismiss it early  
- Mouse events pass through everywhere except the character and flashcard, so underlying apps remain clickable  

---

## Quit

Press `Ctrl + C` in the terminal.

---

## Vocabulary Source

Data comes from:  
https://github.com/lxl66566/Japanese-Chinese-thesaurus/releases/tag/v1.1

Download `final.json` and place it at:

```
Sources/Janabi/vocabulary.json
```

- Original Chinese definitions are in **Simplified Chinese**  
- This project converts them to **Traditional Chinese (Taiwan)** using OpenCC `s2twp` (includes vocabulary localization like “文件 → 檔案”, “网络 → 網路”)  
- Only Chinese text is converted; Japanese words and examples are preserved  

The dataset contains ~12,000 words. The app loads it on startup and randomly selects entries.

Example format:

```json
{
  "日本語": "(にほんご[4])Japanese language",
  "...": "..."
}
```

The `(reading[pitch])` part is automatically separated into reading and meaning.

---

## Build as .app (optional)

```bash
swift build -c release
```

Output:

```
.build/release/Janabi
```

---

## Notes

- macOS may ask for permission on first launch  
- Fullscreen apps will cover the character (macOS window behavior)  
- On multi-monitor setups, it appears on the main display  

---

## Tech Stack

- Swift Package (`swift-tools-version:5.9`, macOS 13+)  
- SwiftUI `Canvas` for pixel sprite and walking animation  
- AppKit transparent borderless `NSWindow` with `.floating` level  
- Mouse passthrough via `NSEvent.mouseLocation` polling + `ignoresMouseEvents` toggle  

---

## Development

This project was developed with the assistance of Claude Code.