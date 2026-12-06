# Product Requirements Document (PRD)
## **Hope for the Future 3D** *(Working Title)*

> **Referensi Utama:** *Runehold* (ByteSide Studio), *Thronefall*, *Kingdom: Two Crowns*  
> **Target Engine:** Godot Engine 4.7 (GDScript)  
> **Status Dokumen:** Draft v1.0 (Menunggu Review & Konfirmasi)

---

## 1. Ringkasan Eksekutif & Visi Produk

**Hope for the Future 3D** adalah game **2.5D Action Base-Building Defense + Roguelite** berlatar dunia *medieval dark-fantasy* bergaya visual **3D Low-Poly bertekstur Pixel Art** dengan pencahayaan dinamis atmosferik.

Pemain berperan sebagai seorang penjaga/hero yang terdampar di dunia penuh kegelapan. Pada **siang hari**, pemain membangun benteng, mengelola ekonomi desa, dan menjelajahi hutan untuk mencari harta, *relics*, serta merekrut penduduk yang tersesat. Pada **malam hari**, pemain harus turun langsung bertempur bersama menara dan penduduknya untuk mempertahankan api unggun pusat (*Central Bonfire*) dari gelombang monster yang makin kuat—sambil mengumpulkan energi rune untuk menyalakan **Ancient Rune Portal** demi kabur ke dunia berikutnya.

### Nilai Jual Utama (USP)
1. **Hands-On Action + Strategy:** Pemain tidak sekadar klik dari atas seperti *tower defense* pasif, tetapi ikut menebas gerombolan musuh secara langsung (*action combat* responsif).
2. **Estetika 2.5D Pixel-3D + Kontras Lighting:** Aset *low-poly* bertekstur *pixel art* tajam dipadukan dengan siklus pencahayaan siang-sore-malam, bayangan real-time, api unggun hangat (*warm amber*), dan sihir biru neon (*arcane blue*).
3. **Minimalis namun Dalam (Roguelite Replayability):** Interaksi bangun/upgrade langsung di dunia game (*hold-to-interact* tanpa menu rumit), dipadukan dengan sistem *RPG stats* dan tumpukan *relics* yang membuat setiap *run* punya *build* berbeda.

---

## 2. Target Platform & Spesifikasi Teknis

| Aspek | Target |
| :--- | :--- |
| **Platform Utama** | PC (Linux & Windows) |
| **Game Engine** | Godot Engine 4.7 (`Forward+` atau `Mobile` renderer dengan Glow/Shadow) |
| **Bahasa Pemrograman** | GDScript (Typed GDScript 4.x) |
| **Kontrol** | Keyboard + Mouse (`WASD` gerak, `LMB` serang, `Space` dash, `E` / `Hold` bangun & interaksi, `Q/R` skill) — dukungan Gamepad opsional di tahap lanjutan |
| **Target Performa** | Stabil 60 FPS dengan 80–150 musuh aktif bersamaan |
| **Durasi 1 Run (1 World)** | 15–25 menit (5–7 siklus siang–malam) |

---

## 3. Core Gameplay Loop (Siklus Siang–Malam)

```mermaid
flowchart LR
    A["Siang: Eksplorasi & Bangun Base"] --> B["Sore: Persiapan Akhir & Posisi"]
    B --> C["Malam: Action Defense vs Wave Musuh"]
    C --> D{"Bonfire & Hero Selamat?"}
    D -- "Ya" --> E["Dapat Gold + Rune Charge"]
    E --> F{"Portal Rune Penuh?"}
    F -- "Belum" --> A
    F -- "Penuh" --> G["Aktifkan Portal → Dunia Berikutnya"]
    D -- "Tidak" --> H["Run Selesai (Ringkasan & Retry)"]
```

### 3.1 Fase Siang (Preparation, Economy & Exploration)
* **Durasi:** Fleksibel atau timer terukur (misal 90–120 detik) dengan opsi tombol **"Skip to Night"** jika pemain sudah siap.
* **Membangun & Upgrade Markas:** Pemain berjalan mendekati *build plot* di sekitar *Central Bonfire*, lalu menahan tombol interaksi (`E`) dengan indikator progres melingkar (*world-space circular progress*) untuk membangun atau menaikkan level bangunan.
* **Eksplorasi Hutan:** Pemain keluar dari benteng untuk:
  * Menemukan **Reruntuhan Batu / Monolit** untuk membuka *Relic* atau *Rune Shard*.
  * Menemukan **Perkemahan Liar (*Lost Souls*)** untuk merekrut penduduk/pekerja baru.
  * Mengumpulkan peti emas atau membasmi camp monster kecil di siang hari.
* **Otomatisasi Ekonomi:** Penduduk yang direkrut dari bangunan seperti **Harvester Hut** akan otomatis memanen ladang gandum/sumber daya dan menyetor koin ke markas.

### 3.2 Fase Malam (Action Defense & Survival)
* **Transisi Visual:** Cahaya matahari meredup menuju *golden hour*, lalu berubah menjadi malam biru gelap dingin; obor, api unggun, dan lentera otomatis menyala terang.
* **Serangan Bergelombang (*Waves*):** Musuh muncul dari tepi hutan/titik spawn dari beberapa arah, menargetkan tembok, bangunan, pasukan, hero, dan akhirnya **Central Bonfire**.
* **Pertarungan Aktif:** Pemain bertempur langsung (melee combo, dash, skill area) untuk membantu titik tembok yang terancam jebol, dibantu tembakan otomatis dari *Watchtower* dan *Guard/Archer*.
* **Eskalasi:** Setiap malam jumlah musuh, HP, kecepatan, dan variasi kelas musuh bertambah.

### 3.3 Kondisi Menang & Kalah
* **Menang (Escape World):** Mengisi seluruh slot **Rune Ring** pada **Ancient Rune Portal** (didapat dari bertahan tiap malam + eksplorasi monolit). Setelah semua rune menyala biru, pemain berinteraksi dengan portal untuk menyelesaikan stage / lanjut ke dunia berikutnya.
* **Kalah:** **Central Bonfire** hancur (HP = 0) atau Hero mati (dengan opsi respawn penalti atau langsung Game Over pada mode Roguelike).

---

## 4. Sistem Mekanik Detail

### 4.1 Hero & Sistem Statistik RPG
Ditampilkan ringkas pada panel kiri bawah layar (seperti referensi *Runehold*):
* **Max Health** — Darah maksimum hero (regenerasi saat siang / dekat api unggun).
* **Move Speed** — Kecepatan gerak & eksplorasi.
* **Attack Speed** — Kecepatan ayunan serangan melee.
* **Attack Damage** — Kerusakan dasar tiap tebasan.
* **Crit Chance & Crit Damage** — Peluang & pengali serangan kritikal (angka damage kuning/besar).
* **Armor** — Pengurangan kerusakan masuk.
* **Lifesteal** — Persentase HP pulih dari damage yang dihasilkan.

**Kontrol & Kemampuan Hero (MVP):**
1. **Melee Slash (LMB):** Tebasan sabit (*crescent arc* 120°–150°) mengenai beberapa musuh sekaligus (*cleave*), mendorong mundur ringan (*knockback*).
2. **Dash / Roll (Space):** Gerakan menghindar cepat dengan *invulnerability frames* singkat dan cooldown.
3. **Active Skill 1 — Arcane Cleave / Shockwave (RMB / Q):** Serangan area bertenaga rune (damage besar + efek kilat/api).

### 4.2 Sistem Bangunan & Unit Sekutu (MVP Scope)

| Bangunan | Biaya Awal | Fungsi Utama | Upgrade (Lv 2–3) |
| :--- | :--- | :--- | :--- |
| **Central Bonfire** | Gratis (inti) | Pusat markas, sumber cahaya utama & penyembuhan hero saat siang. Jika hancur = kalah. | Radius cahaya lebih luas, aura buff sekutu, membuka bangunan tier tinggi. |
| **Wooden Wall / Gate** | Murah | Menghalangi jalur musuh di perimeter benteng; pintu gerbang bisa dilalui hero & sekutu. | Upgrade ke Reinforced Wall / Stone Wall (HP tinggi + duri/thorns). |
| **Watchtower** | Sedang | Menembakkan panah/proyektil otomatis ke musuh dalam jangkauan. | Kecepatan tembak lebih tinggi, proyektil api/piercing. |
| **Harvester Hut** | Sedang | Merekrut **Harvester Villager** yang otomatis bekerja di ladang gandum & menghasilkan Gold tiap siang. | Tambah jumlah harvester / hasil panen lebih besar. |
| **Wheat Field (Farm)** | Murah | Sumber panen untuk Harvester; menghasilkan koin berkala setiap siklus. | Hasil panen meningkat. |
| **Guard Post / House** | Sedang–Tinggi | Merekrut unit **Militia / Archer** yang berpatroli dan membantu bertarung saat malam. | Unit lebih kuat & jumlah sekutu bertambah. |
| **Ancient Rune Portal** | Unik di Peta | Objektif akhir dunia; menyalakan lingkaran rune biru saat progres tercapai. | Terbuka setelah semua rune aktif. |

### 4.3 Variasi Musuh (MVP Scope)
1. **Shadow Imp / Swarmer:** Cepat, HP rendah, menyerang berkelompok.
2. **Skeleton Raider / Fighter:** Seimbang, menyerang tembok & sekutu dari jarak dekat.
3. **Siege Brute / Wall-Breaker:** Lambat, HP tebal, memberikan damage ekstra besar ke tembok & bangunan.
4. **Cursed Archer / Mage:** Menyerang dari jarak jauh (proyektil menyala merah/ungu).
5. **Night Warden (Mini-Boss Malam Terakhir):** Ukuran besar, serangan area, menjatuhkan *Rune Shard* & *Relic* langka.

### 4.4 Sistem Relics (Roguelite Build — 10 Relic Awal)
Ditampilkan sebagai deretan ikon vertikal di sisi kanan layar, bisa didapat dari eksplorasi reruntuhan/shrine atau hadiah selesai malam:
1. *Vampiric Fang* (+8% Lifesteal)
2. *Storm Sigil* (20% peluang memicu petir berantai saat hit)
3. *Haste Charm* (+20% Attack Speed)
4. *Ironbark Resin* (+35% HP seluruh Tembok)
5. *Merchant's Pouch* (+25% perolehan Gold dari panen & musuh)
6. *Executioner's Edge* (+15% Crit Chance, +40% Crit Damage)
7. *Ember Heart* (Menara menembakkan panah api dengan efek burn)
8. *Windstride Boots* (+18% Move Speed, cooldown Dash berkurang)
9. *Guardian Plate* (+15 Armor)
10. *Soul Lantern* (Sekutu di sekitar hero mendapat +20% Attack Speed)

---

## 5. Art Direction & Pipeline Visual (True HD-2D Hybrid: `Sprite3D` + 3D Diorama)

### 5.1 Spesifikasi Gaya Visual
* **Pendekatan Hybrid HD-2D (Sesuai Referensi *Runehold*):**
  * **Karakter (Hero, Villager, Musuh):** **2D Pixel-Art `Sprite3D`** (*sprite sheet* `48×48` px per frame, `billboard = Fixed Y`, `shaded = true`, `alpha_cut = Discard`, `texture_filter = Nearest`, `cast_shadow = On`) sehingga siluet karakter memiliki *dark outline* tajam ala 2D namun tetap menerima pencahayaan dinamis dan memancarkan bayangan 3D nyata di tanah.
  * **Lingkungan & Bangunan:** **3D Low-Poly** (Blender 5.3 → `.glb`) bertekstur pixel lembut (`Nearest` filter) — tembok reruntuhan batu berlumut, barikade kayu berduri, pondok kayu (*Harvester Hut*), petak ladang bertanah gembur, api unggun batu, pohon pinus bertingkat, dan monolit rune.
  * **Tanah & Flora Rimbun:** Permukaan tanah memakai shader organik prosedural (`organic_ground.gdshader`) tanpa garis kotak tile kaku, dipadukan ribuan *crossed-card* flora pixel (`MultiMeshInstance3D` pakis, rumput olive, bunga pink/oranye, gandum emas, serta bunga biru yang berpendar lembut saat malam).
* **Texture Filtering (WAJIB):** Mode `Nearest` pada seluruh `Sprite3D` dan material 3D (`BaseMaterial3D.TEXTURE_FILTER_NEAREST`).

### 5.2 Kamera, Pencahayaan & Palet Warna
* **Kamera Miniatur Diorama:** `Camera3D` sudut isometrik ~50° menunduk, FOV sempit (`31°`), dengan **Tilt-Shift Depth of Field (`CameraAttributesPractical`)** dinamis agar bagian depan & jauh sedikit blur sementara area hero/markas tetap tajam, ditambah *trauma² screen shake* dan *zoom*.
* **Palet Siklus Waktu:**
  * **Siang:** Cahaya hangat lembut, padang rumput hijau *olive-sage* teduh dan bayangan diagonal tegas.
  * **Sore (*Golden Hour / Sunset*):** Cahaya matahari rendah oranye-amber pekat, bayangan memanjang dramatis, api unggun & lentera mulai menyala hangat.
  * **Malam:** Ambient *emerald-teal / twilight blue* yang dalam, kontras hangat dari api unggun, obor, lentera pondok, kunang-kunang kuning (*fireflies*), serta bunga liar biru dan rune yang berpendar lembut.
* **Post-Processing (`WorldEnvironment`):**
  * `Tone Mapping`: `AgX` (`Environment.TONE_MAPPER_AGX`) dengan `Glow / Bloom` lembut untuk api, tebasan senjata, kunang-kunang, dan aksen rune.

### 5.3 VFX & Game Feel (*Juice*)
* Tebasan pedang berbentuk bulan sabit bercahaya (*custom mesh/shader trail*).
* *Hit flash* putih 0.08 detik + dorongan mundur (*knockback*) saat musuh kena pukul.
* *Floating Damage Numbers* (putih = normal, kuning besar = crit, merah = hero kena hit).
* Partikel bara api naik dari api unggun, serpihan kayu/batu saat bangunan dibangun atau diserang, efek petir & ledakan.

---

## 6. Desain UI / UX

* **Tengah Bawah:** HP Bar Hero (merah), Stamina/Skill Cooldown Icons.
* **Kiri Bawah:** Ringkasan Statistik RPG (ikon + angka tipis, tidak mengganggu pandangan).
* **Kanan Layar (Vertikal):** Deretan ikon *Relics* aktif (hover menampilkan deskripsi singkat).
* **Kanan Atas:** Indikator Hari/Malam (ikon Matahari/Bulan + nomor malam), jumlah **Gold**, dan progres **Rune Portal**.
* **World-Space UI:**
  * Lingkaran progres interaksi (`Hold E`) langsung di atas plot bangunan / shrine.
  * *Floating Tooltip Card* gelap semi-transparan saat mendekati/hover bangunan (nama bangunan, fungsi, biaya upgrade — seperti kartu *Harvester Hut* di referensi).

---

## 7. Arsitektur Teknis (Godot 4.7)

```text
hope-for-the-future-3d/
├── project.godot
├── PRD.md
├── assets/
│   ├── models/          # .glb dari Blender / Blockbench
│   ├── textures/        # Pixel art PNG (Nearest filter)
│   ├── sprites/         # UI icons, particles, 2D sprites
│   ├── shaders/         # Slash VFX, water, foliage sway, hit flash
│   └── audio/           # BGM & SFX (.ogg / .wav)
├── data/
│   ├── buildings/       # BuildingData (.tres)
│   ├── enemies/         # EnemyData (.tres)
│   ├── relics/          # RelicData (.tres)
│   └── waves/           # WaveConfig (.tres)
├── scenes/
│   ├── main/            # Main.tscn, World.tscn
│   ├── player/          # Hero.tscn
│   ├── buildings/       # Bonfire, Wall, Watchtower, HarvesterHut, Farm, Portal
│   ├── units/           # VillagerHarvester, Guard, Enemy variants
│   ├── environment/     # PineTree, StoneRuin, Lake, GrassMultiMesh
│   ├── vfx/             # SlashVFX, HitParticles, DamageNumber
│   └── ui/              # HUD.tscn, BuildTooltip.tscn, GameOver.tscn
└── scripts/
    ├── autoload/        # GameEvents.gd, GameManager.gd, AudioManager.gd
    ├── systems/         # DayNightSystem.gd, WaveSpawner.gd, BuildSystem.gd, RelicSystem.gd
    ├── entities/        # HeroController.gd, EnemyAI.gd, VillagerAI.gd, BuildingBase.gd
    └── ui/              # HUDController.gd
```

### Prinsip Arsitektur
* **Data-Driven (`Resource`):** Semua stat bangunan, musuh, gelombang malam, dan relic disimpan sebagai `Resource` (`.tres`) sehingga mudah di-balancing tanpa ubah kode inti.
* **Event Bus (`GameEvents` Autoload):** Komunikasi longgar lewat signal (`night_started`, `day_started`, `gold_changed`, `building_constructed`, `enemy_killed`, `relic_acquired`, `portal_charged`).
* **Pathfinding (`NavigationRegion3D`):** Musuh dan penduduk memakai `NavigationAgent3D`; musuh otomatis menyerang tembok jika jalur menuju api unggun terhalang.

---

## 8. Roadmap Pengembangan Bertahap

### Milestone 1 — Core Prototype & Lighting Atmosphere (Playable Greybox)
- [x] Inisialisasi proyek Godot 4.7 + struktur folder & Autoloads.
- [x] Peta dasar 3D + kamera isometrik + rumput & pohon placeholder *(diperkuat langsung dengan aset 3D low-poly bertekstur pixel dari Blender)*.
- [x] Hero movement (`WASD`), dash (`Space`), melee slash (`LMB`) dengan VFX bulan sabit & damage numbers *(plus skill `Arcane Cleave`, SFX prosedural, hit-stop, dan trauma camera shake)*.
- [x] Sistem siklus Siang–Sore–Malam dengan transisi pencahayaan & api unggun menyala hangat *(ditambah 8 obor gerbang, monolit rune bercahaya biru, dan gelombang Shadow Raider malam)*.

### Milestone 2 — Base Building & Economy Loop
- [x] Central Bonfire (HP pool, upgrade Lv 1–3, cahaya adaptif, world-space HP bar, dan aura penyembuhan/attack sekutu).
- [x] Sistem plot bangunan (*hold-to-build* `E`, tooltip proyeksi world-space, ekonomi Gold).
- [x] Bangunan MVP: Fortified Gate (kayu berduri → palisade → batu, penghalang musuh Layer 6), *Watchtower* (panah otomatis + burn), *Harvester Hut* & *Wheat Field* (panen otomatis AI Villager + pemasukan fajar), serta *Guard Post* (AI Guard Archer).

### Milestone 3 — Night Waves, Combat & Roguelite Progression
- [x] `WaveSpawner` 5+ malam dengan 5 kelas musuh (*Shadow Imp Swarmer*, *Skeleton Raider*, *Siege Brute*, *Cursed Mage/Archer*, serta mini-boss *Night Warden* dengan serangan area).
- [x] Panel Statistik RPG (kiri bawah) + sistem 10 **Relics** bertumpuk (deretan kanan + modal pilihan 3 kartu `[1/2/3]`) + *Exploration POIs* (*Forest Shrine*, *Treasure Chest*, *Lost Soul* di hutan).
- [x] **Ancient Rune Portal** dengan 5 kristal rune berputar menyala hingga layar ringkasan menang/kalah dan *Play Again* (`[R]`).

### Milestone 4 — 2.5D Pixel-Textured Art, Audio & Polish
- [x] Pembuatan aset 3D low-poly bertekstur pixel art (Blender 5.3 + tekstur pixel) + sprite sheet `Sprite3D` + ikon 10 relic.
- [x] Shader air pixel, goyangan rumput/pohon camera-aligned, Tilt-Shift DoF terpusat di Hero (`[B]`), hit flash, partikel bara & serpihan.
- [x] 19 SFX prosedural (pedang, bangun, koin, panah, petir, tembok, relic, portal, menang/kalah) & BGM dinamis siang/malam (`crossfade`), terverifikasi lewat test suite `tests/test_full_game.gd`.

*(Catatan: Optimasi khusus platform Mobile / Android ditunda sesuai permintaan ke fase akhir setelah Milestone 4 selesai.)*

---

## 9. Audit Environment, Skill & Aplikasi Terpasang

Hasil pemindaian dan instalasi pada mesin lokal (`Linux`, GPU `AMD Radeon Graphics` OpenGL 4.6, Display `:0`):

### 9.1 Aplikasi & Tools Lokal
| Kategori | Aplikasi / Tool | Status | Lokasi / Versi |
| :--- | :--- | :--- | :--- |
| **Game Engine** | **Godot Engine** | ✅ Terpasang (`4.7.2.stable`) | `/home/server/.local/bin/godot` |
| **3D Modeling & Render** | **Blender** | ✅ Terpasang (`5.3.0`) | `/home/server/.local/bin/blender` |
| **3D Low-Poly / Pixel UV** | **Blockbench** | ✅ Terpasang (`5.2.4`) | `/usr/bin/blockbench` (`dpkg`) |
| **Pixel Art & Animasi** | **LibreSprite** | ✅ Terpasang (`1.3`) | `/home/server/.local/bin/libresprite` (AppImage) |
| **Pixel Art (Godot-based)** | **Pixelorama** | ✅ Terpasang (`1.2.4`) | `/home/server/.local/bin/pixelorama` |
| **2D Painting / Tekstur** | **Krita** | ✅ Terpasang (`5.2.11`) | `/snap/bin/krita` |
| **Audio / BGM DAW** | **LMMS** | ✅ Terpasang (`1.2.2`) | `/usr/bin/lmms` (`apt`) |
| **Audio / SFX Generator** | **jsfxr (`sfxr-to-wav`)** | ✅ Terpasang (`1.4.0`) | `/home/server/.local/bin/sfxr-to-wav` |
| **Scripting & Runtime** | **Python 3.14 (`PIL`, `numpy`, `wave`), Node v26, `uv/uvx` `0.13.13`, ImageMagick, FFmpeg, Git, `gh`** | ✅ Terpasang | Siap untuk generator tekstur, konversi aset & otomatisasi |
| **Aseprite (Proprietary)** | **Aseprite** | ⏭️ Dilewati | Digantikan penuh oleh **LibreSprite 1.3** + **Pixelorama 1.2.4** |

### 9.2 MCP Server Terkonfigurasi (`/home/server/.gemini/config/mcp_config.json`)
* ✅ `godot` (`@coding-solo/godot-mcp`) — aktif dan terhubung ke Godot `4.7.2.stable`.
* ✅ `blender` (`mcp-for-blender`) & `blender-kiln_kiln-studio` — terpasang *(untuk mode live, buka Blender → sidebar MCP → Connect; CLI headless langsung siap)*.
* ✅ `libresprite` (`/home/server/.local/bin/libresprite-mcp`) — bridge script terpasang di `/home/server/.config/libresprite/scripts/mcp.js` *(aktivasi 1x: buka LibreSprite → `File > Scripts > mcp.js` → klik Connect)*.
* ✅ `blockbench-headless` (`github:jasonjgardner/blockbench-mcp-plugin`, `1.10.1`, `--root /home/server/project`) — aktif headless tanpa perlu membuka GUI Blockbench.
* ✅ `blockbench` (`http://localhost:3005/bb-mcp`) — terkonfigurasi untuk mode GUI live *(aktivasi 1x: ubah `MCP Server Port` ke `3005` lalu muat plugin [mcp.js](file:///home/server/.local/opt/blockbench-mcp/mcp.js) / URL `https://jasonjgardner.github.io/blockbench-mcp-plugin/mcp.js`)*.

*(Catatan: Penambahan entri MCP baru di `mcp_config.json` mulai aktif pada sesi Antigravity setelah reload/restart.)*

### 9.3 Antigravity Skill Plugins Terpasang (`/home/server/.gemini/config/plugins/`)
* ✅ **`godot-prompter`** (`1.18.0`, dari `jame581/GodotPrompter`) — **59 skills + 9 agents** untuk Godot 4.x (GDScript/C#, state machine, shader, UI, animasi, optimasi, arsitektur).
* ✅ **`awesome-gamedev-godot`** (`1.0.0`, dari `gamedev-skills/awesome-gamedev-agent-skills`) — **41 skills** terverifikasi Godot 4.7.2, disiplin inti (game feel, shader, audio, AI, kamera, UI, pembuatan aset), dan genre/workflow (roguelike, tower-defense, RPG, survival-crafting, steam/itch publish).
* ✅ **`blockbench-skills`** (`1.0.0`, dari `jasonjgardner/blockbench-mcp-project`) — **15 skills** untuk modeling, pixel texturing, PBR materials, animasi, dan workflow headless `.bbmodel`.
* ✅ **`blender-agent-skills` (`1.3.2`, 28 skills) + `blender-kiln` (`3.0.0`, 1 skill + MCP)** — sudah terpasang sebelumnya untuk workflow Blender 5.3.
