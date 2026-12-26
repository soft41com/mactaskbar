# MacBar — Native Windows 11 Taskbar for macOS

> **English** | **[Türkçe](#-türkçe-açıklama)**

**MacBar** is a lightweight, 100% native **Swift / SwiftUI + AppKit** macOS application that brings the complete **Windows 11 (24H2 / 25H2)** taskbar experience to Mac computers—featuring a Mac/Apple Start button, native Acrylic/Mica translucency, real macOS window management, live window hover previews, Jump Lists, Start Menu, Search, Widgets Board, Quick Settings, Calendar & Focus Sessions, Task View, Run dialog, multi-monitor support, and automatic launch at login.

---

## English Documentation

### Key Features (Windows 11 24H2 / 25H2 1-to-1 Parity)

#### 1. Taskbar Surface & Behaviors
- **Native Acrylic / Mica Material**: Built with `NSVisualEffectView`, crisp Fluent elevation borders, Light / Dark / System appearance modes, and customizable Windows 11 accent colors (with optional accent color tinting on the taskbar).
- **Free Screen Positioning (25H2)**: Dock the taskbar to **Bottom**, **Top**, **Left**, or **Right** (vertical layout automatically adapts controls and system tray).
- **Alignment & Compact Sizing**: Switch between **Center** and **Left** alignment, plus **Compact (Small)**, **Normal (48px)**, and **Large (56px)** sizes.
- **Auto-Hide Taskbar**: Smoothly collapses off-screen and slides back in when the cursor touches the screen edge; stays open while any flyout or preview is active.
- **Combine Taskbar Buttons & Hide Labels**:
  - **Always**: Groups multiple windows under a single icon with Windows 11's stacked-card visual cue.
  - **When taskbar is full**: Automatically switches between uncombined and combined based on open window count.
  - **Never**: Displays every open window as its own taskbar button with its live window title and individual active highlight pill—clicking an inactive window raises that exact window; clicking the already-active window minimizes only that window.
- **Multi-Monitor Support**: Synchronized taskbars across all connected displays (`All taskbars`, `Main + where open`, or `Where open only`).
- **Drag & Drop**: Drag pinned app icons to reorder them, or drag files directly from Finder onto any taskbar app icon to open them with that app.
- **Mac (Apple) Start Button**: Fluent-styled Apple logo with left-click for Start Menu and **right-click for the `Win + X` Power User Menu**.

#### 2. Live Hover Previews & Jump Lists
- **Hover Window Previews (Aero Peek)**: Hovering over any running app reveals floating preview cards with live window screenshots (`ScreenCaptureKit`), window titles, one-click focus, and a hover close (`×`) button.
- **Right-Click Jump Lists**: Right-clicking any taskbar app icon opens a Fluent Jump List showing open windows, **New window**, **Pin / Unpin from taskbar**, **Show in Finder**, **Minimize / Hide**, **Close / Quit**, and **End task (Force Quit)**.

#### 3. Start Menu (Windows 11 25H2 Unified Scrollable Layout)
- Single continuous scrollable layout with granular toggles for **Pinned**, **Recommended**, and **All Apps** sections, plus selectable menu sizes (**Small**, **Default**, **Large**).
- **3 Switchable All Apps Views**:
  - **Category View**: Automatically organizes installed macOS apps into 2×2 Fluent folder cards (Productivity, Developer Tools, Internet & Social, Creativity & Media, Utilities, System).
  - **Grid View**: Clean alphabetical icon grid.
  - **List View**: Classic A–Z grouped list.
- **Recommended Section**: Live recently modified files from Desktop, Documents, and Downloads.
- **Footer**: Real macOS user profile, quick folder shortcuts (Home, Downloads, Documents, Settings), and **Power Menu** (Lock, Sleep, Restart, Shut Down).

#### 4. Search, Task View & Run Dialog (`Win + R`)
- **4 Taskbar Search Styles**: Search box, Search icon & label, Search icon only, or Hidden.
- **Unified Search Flyout**: Category tabs (`All`, `Apps`, `Documents`, `Settings`, `Web`), real **Spotlight (`mdfind`)** file search, built-in **instant calculator** (e.g., `24*18+5`), macOS System Settings deep links, web search, and a Windows 11-style right-hand action preview pane.
- **Task View**: Visual overview grid of all open windows with live thumbnails, live filtering, per-window close button, and one-click **Mission Control / Spaces** integration.
- **Run Dialog**: Launch macOS apps, paths (`~/Downloads`), URLs, or classic Windows aliases (`cmd`, `taskmgr`, `calc`, `notepad`, `explorer`).

#### 5. Widgets Board
- Live weather button on the taskbar powered by **Open-Meteo** (no API key required, custom city picker, °C / °F toggle).
- Expandable / compact board with customizable cards: **Weather**, **System Monitor** (real-time CPU, RAM, Disk rings), **To Do** checklist, **Sticky Notes**, **World Clocks**, and **Quick Access** folders.

#### 6. System Tray, Quick Settings & Calendar / Focus Sessions
- **Hidden Icons Overflow (`^`)**: Compact launcher for Activity Monitor, Terminal, Snipping Tool, Disk Utility, System Settings, MacBar Settings, Dock auto-hide toggle, and Run dialog.
- **Keyboard Layout Switcher**: Real-time macOS input source indicator (`ENG`, `TUR`, etc.) via Carbon `TIS` with one-click layout switching.
- **Quick Settings Flyout**:
  - **Media Controls** (Music / Spotify prev, play/pause, next).
  - **Editable Quick Tiles**: Wi-Fi (real SSID & toggle), Bluetooth, Do Not Disturb, **live macOS Dark/Light Mode toggle**, Battery Info, **Keep Awake (Caffeine)**, Snipping Tool, Lock Screen, Accessibility.
  - **Display Brightness Slider** & **CoreAudio System Volume Slider** with mute toggle and expandable **Audio Output Device Picker** (MacBook Speakers, AirPods, HDMI, etc.).
  - **Live Battery Status** via `IOKit` (percentage, charging state, time remaining).
- **Notification Center + Calendar + Focus Sessions**:
  - Notification Center with Do Not Disturb and Clear All.
  - Interactive monthly calendar with month navigation.
  - Built-in **Focus Sessions** countdown timer that enables Do Not Disturb and displays a live countdown pill directly on the taskbar.
- **Show Desktop Sliver**: Clickable far-right edge strip to hide/restore all open windows.

#### 7. Auto-Start at Login & macOS Integration
- **Automatic Startup**: Configures a macOS `LaunchAgent` (`~/Library/LaunchAgents/com.macbar.win11taskbar.plist`) so MacBar starts automatically whenever your Mac restarts or powers on. Toggleable anytime in **Settings → macOS & Permissions**.
- **Native macOS Dock Helper**: One-click toggle in Settings to auto-hide or restore the built-in macOS Dock.

---

### Requirements
- **macOS 14.0 (Sonoma) or newer** (Apple Silicon & Intel supported)
- **Swift / Xcode Command Line Tools** (`xcode-select --install`)

### Build & Run
```bash
git clone https://github.com/soft41com/mactaskbar.git
cd mactaskbar
chmod +x build-app.sh
./build-app.sh
open MacBar.app
```

Optionally copy `MacBar.app` to `/Applications` for permanent installation:
```bash
cp -R MacBar.app /Applications/
open /Applications/MacBar.app
```

### Recommended macOS Permissions
Open **Taskbar Settings → macOS & Permissions** (or right-click the taskbar → **Taskbar settings**):
1. **Accessibility (`System Settings → Privacy & Security → Accessibility`)**: Enables reading real per-window titles (e.g., Chrome webpage titles), instant per-window focusing, individual window minimizing, and closing windows from hover previews.
2. **Screen Recording (`System Settings → Privacy & Security → Screen Recording`)**: Optional—enables live pixel-accurate window thumbnail previews on taskbar hover and inside Task View.

### Global Keyboard Shortcuts

| Action | Shortcut |
| --- | --- |
| Open Start Menu | `⌥ Space` |
| Open Search | `⌃ ⌥ S` |
| Open Quick Settings | `⌃ ⌥ A` |
| Open Calendar & Notifications | `⌃ ⌥ N` |
| Open Widgets Board | `⌃ ⌥ W` |
| Show / Restore Desktop | `⌃ ⌥ D` |
| Open Run Dialog | `⌃ ⌥ R` |
| Open Task View | `⌃ ⌥ Tab` |

### Project Architecture
```text
Sources/MacBar/
├── AppDelegate.swift                 # Lifecycle, menu bar status icon, startup wiring
├── main.swift                        # MainActor app entrypoint
├── Models/
│   ├── SettingsModel.swift           # Persisted JSON settings & Windows 11 configuration enums
│   └── AppItem.swift                 # App, Window, RecentFile, Notification, Weather & Audio models
├── Services/
│   ├── AppManager.swift              # App discovery, running apps, pinning, drag/drop, Spotlight, math
│   ├── WindowTracker.swift           # CGWindowList + AXUIElement + ScreenCaptureKit thumbnails & per-window focus
│   └── SystemServices.swift          # CoreAudio, IOKit Battery, CoreWLAN, TIS Input, Dark Mode, LaunchAgent, Hotkeys
├── Theme/
│   └── FluentTheme.swift             # NSVisualEffectView Acrylic/Mica surfaces, Mac logo, Fluent sliders & buttons
├── Windows/
│   └── TaskbarWindowController.swift # Multi-monitor NSPanel management, auto-hide, flyout & preview anchoring
└── Views/
    ├── TaskbarView.swift             # Main horizontal/vertical taskbar & system tray
    ├── HoverPreviewView.swift        # Live hover window thumbnail strip
    ├── StartMenuView.swift           # Windows 11 25H2 unified Start Menu
    ├── SearchFlyoutView.swift        # Search with Spotlight, calculator & preview pane
    ├── WidgetsFlyoutView.swift       # Customizable Widgets Board
    ├── QuickSettingsView.swift       # Quick Settings tiles, brightness, volume & audio device switcher
    ├── NotificationCalendarView.swift# Notification Center, interactive Calendar & Focus Sessions timer
    ├── TrayExtrasView.swift          # Overflow (^), Input Switcher, Win+X menu, Jump Lists & Run Dialog
    ├── TaskViewOverlay.swift         # Task View open window grid & Mission Control launcher
    └── SettingsView.swift            # Full Windows 11-style Personalization > Taskbar Settings app
```

---

## Türkçe Açıklama

**MacBar**, macOS bilgisayarlar için %100 yerel **Swift / SwiftUI + AppKit** ile geliştirilmiş, **Windows 11 (24H2 / 25H2)** görev çubuğunun tüm özelliklerini bire bir sunan hafif ve hızlı bir görev çubuğu uygulamasıdır. Görev çubuğunda **Mac (Apple) logosu** kullanır, gerçek macOS pencere yönetimi sağlar ve bilgisayar yeniden başladığında otomatik olarak açılır.

### Öne Çıkan Özellikler

#### 1. Görev Çubuğu Yüzeyi ve Davranışları
- **Acrylic / Mica Şeffaf Tasarım**: Gerçek macOS `NSVisualEffectView` bulanıklık efekti, Sistem / Koyu / Açık tema desteği ve özelleştirilebilir vurgu renkleri.
- **Serbest Konumlandırma (25H2)**: Görev çubuğunu ekranın **Alt**, **Üst**, **Sol** veya **Sağ** kenarına sabitleyebilirsiniz (dikey konumda arayüz otomatik uyum sağlar).
- **Hizalama ve Boyut**: **Orta / Sol** hizalama ve **Compact (Küçük) / Normal (48px) / Büyük (56px)** boyut seçenekleri.
- **Otomatik Gizleme (Auto-Hide)**: Fare ekran kenarına yaklaştığında yumuşak animasyonla açılır, menüler açıkken gizlenmez.
- **Düğmeleri Birleştirme ve Etiketleri Gizleme (Combine Buttons)**:
  - **Her zaman (Always)**: Aynı uygulamanın pencerelerini tek ikonda gruplar (çok pencereli uygulamalarda üst üste kart görünümü).
  - **Görev çubuğu dolduğunda (When taskbar is full)**: Pencere sayısına göre otomatik geçiş yapar.
  - **Asla (Never)**: Her açık pencereyi kendi başlığıyla ayrı düğme olarak gösterir; tıklanan tam pencereyi öne getirir, zaten aktif olan pencereye tekrar tıklanınca yalnızca o pencereyi küçültür.
- **Çoklu Monitör Desteği**: Bağlı tüm ekranlarda senkronize görev çubuğu ve ekran bazlı pencere gösterim kuralları.
- **Sürükle-Bırak**: Sabitlenen uygulamaları sürükleyerek sıralayabilir veya Finder’dan dosya sürükleyip görev çubuğundaki bir uygulamanın üzerine bırakarak doğrudan o uygulamayla açabilirsiniz.
- **Mac (Apple) Başlat Düğmesi**: Sol tıkla Başlat Menüsü, **sağ tıkla `Win + X` Güç Kullanıcı Menüsü** açılır.

#### 2. Canlı Pencere Önizlemeleri (Hover Previews) ve Jump List’ler
- **Üzerine Gelince Canlı Önizleme**: Açık bir uygulamanın üzerine fareyle gelindiğinde `ScreenCaptureKit` destekli canlı pencere önizleme kartları açılır; tek tıkla ilgili pencereye geçebilir veya `×` ile doğrudan o pencereyi kapatabilirsiniz.
- **Sağ Tık Jump List Menüsü**: Açık pencereler listesi, **Yeni pencere**, **Görev çubuğuna sabitle / kaldır**, **Finder’da göster**, **Simge durumuna küçült / gizle**, **Kapat / Çık** ve **Görevi Sonlandır (Force Quit)**.

#### 3. Başlat Menüsü (Windows 11 25H2 Birleşik Düzen)
- **Sabitlenenler (Pinned)**, **Önerilenler (Recommended — Masaüstü/Belgeler/İndirilenler son dosyaları)** ve **Tüm Uygulamalar (All Apps)** bölümleri tek kaydırılabilir yüzeyde ve ayrı ayrı açılıp kapatılabilir.
- **3 Farklı Tüm Uygulamalar Görünümü**: **Kategori (2×2 klasör kartları)**, **Izgara (Grid)** ve **Alfabetik Liste (List)**.
- Alt kısımda macOS kullanıcı profili, hızlı klasör kısayolları ve **Güç Menüsü** (Kilitle, Uyku, Yeniden Başlat, Kapat).

#### 4. Arama, Task View ve Çalıştır (Run) Penceresi
- **4 Arama Stili**: Arama kutusu, İkon + etiket, Sadece ikon veya Gizli.
- **Gelişmiş Arama**: Uygulamalar, **Spotlight (`mdfind`)** dosya/klasör araması, **anlık hesap makinesi**, macOS Sistem Ayarları kısayolları, web araması ve sağ tarafta eylem önizleme paneli.
- **Task View (Görev Görünümü)**: Tüm açık pencerelerin canlı önizleme ızgarası, anlık filtreleme, pencere kapatma ve tek tıkla **Mission Control / Spaces** geçişi.
- **Çalıştır (Run)**: Uygulama adı, dosya yolu (`~/Downloads`), URL veya Windows komut kısayolları (`cmd`, `taskmgr`, `calc`, `notepad`, `explorer`).

#### 5. Widget Panosu (Widgets Board)
- Görev çubuğunda **Open-Meteo** destekli canlı hava durumu düğmesi (API anahtarı gerektirmez, şehir değiştirme ve °C/°F desteği).
- Genişletilebilir pano üzerinde **Hava Durumu**, **Sistem Monitörü (canlı CPU/RAM/Disk)**, **Yapılacaklar (To Do)**, **Yapışkan Notlar**, **Dünya Saatleri** ve **Hızlı Erişim Klasörleri**.

#### 6. Sistem Tepsisi, Hızlı Ayarlar (Quick Settings) ve Takvim / Odak Oturumları
- **Gizli Simgeler Menüsü (`^`)**: Activity Monitor, Terminal, Ekran Alıntısı, Disk İzlencesi, Sistem Ayarları, MacBar Ayarları ve macOS Dock gizleme kısayolları.
- **Klavye Düzeni Değiştirici**: Aktif macOS klavye dilini (`TUR`, `ENG` vb.) gösterir ve tek tıkla geçiş sağlar.
- **Hızlı Ayarlar (Quick Settings)**: Medya kontrolleri, düzenlenebilir hızlı işlem kutucukları (Wi-Fi, Bluetooth, Rahatsız Etme, **gerçek macOS Koyu/Açık Mod**, Pil Bilgisi, **Uyku Engelleme / Keep Awake**, Ekran Alıntısı, Ekran Kilidi, Erişilebilirlik), **Ekran Parlaklığı**, **CoreAudio Ses Kaydırıcısı + Ses Çıkış Aygıtı Seçici** ve canlı pil durumu.
- **Bildirim Merkezi + Takvim + Odak Oturumları (Focus Sessions)**: Etkileşimli aylık takvim, Rahatsız Etme modu ve görev çubuğunda canlı geri sayım gösteren Odak Oturumu zamanlayıcısı.
- **Masaüstünü Göster Şeridi**: En sağ kenarda tek tıkla tüm pencereleri gizleyip geri getirme.

#### 7. Bilgisayar Açılışında Otomatik Başlatma
- MacBar, `~/Library/LaunchAgents/com.macbar.win11taskbar.plist` üzerinden **LaunchAgent** kaydı oluşturarak Mac kapatılıp açıldığında veya yeniden başlatıldığında otomatik başlar.
- **Taskbar Settings → macOS & Permissions → Launch MacBar automatically at login** seçeneğinden istediğiniz zaman açıp kapatabilirsiniz.

---

### Kurulum ve Çalıştırma (Türkçe)

**Gereksinimler**: macOS 14.0+ ve Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/soft41com/mactaskbar.git
cd mactaskbar
chmod +x build-app.sh
./build-app.sh
open MacBar.app
```

### Önerilen macOS İzinleri
Görev çubuğunda boş bir alana sağ tıklayıp **Taskbar settings → macOS & Permissions** bölümünden aşağıdaki izinleri verebilirsiniz:
1. **Erişilebilirlik (Accessibility)**: Her pencerenin gerçek başlığını (ör. Chrome web sitesi başlıkları) görmek, tekil pencereleri anında öne getirmek, küçültmek ve önizlemeden kapatmak için gereklidir.
2. **Ekran Kaydı (Screen Recording)**: *(İsteğe bağlı)* Görev çubuğu üzerine gelindiğinde ve Task View içinde pencerelerin canlı ekran görüntüsü önizlemelerini göstermek için kullanılır.

### Klavye Kısayolları

| İşlev | Kısayol |
| --- | --- |
| Başlat Menüsünü Aç | `⌥ Space` |
| Aramayı Aç | `⌃ ⌥ S` |
| Hızlı Ayarları Aç | `⌃ ⌥ A` |
| Takvim ve Bildirimleri Aç | `⌃ ⌥ N` |
| Widget Panosunu Aç | `⌃ ⌥ W` |
| Masaüstünü Göster / Geri Getir | `⌃ ⌥ D` |
| Çalıştır (Run) Penceresini Aç | `⌃ ⌥ R` |
| Görev Görünümünü (Task View) Aç | `⌃ ⌥ Tab` |

---

## License / Lisans
MIT License — see [LICENSE](LICENSE) for details.
