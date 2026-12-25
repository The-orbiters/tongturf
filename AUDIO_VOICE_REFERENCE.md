# বল্টু মামার গলি (Boltu Mamar Goli) — Complete Audio Voice Reference

All voice clips live in `/Users/safayetjamil/tongturf/audio/`.

## How to Replace Voices with Custom Studio / AI Voices
- **Format**: Uncompressed `.wav` (**16-bit PCM, Mono**, `16000 Hz`, `22050 Hz`, or `44100 Hz`).
- **Drop-in Replacement**: Overwrite the exact filename in `audio/`. Godot automatically reimports updated `.wav` files.
- **Note on Pitch Shifting (`ParaAudioManager.gd`)**: Current placeholder clips use macOS `Piya` (female Bangla TTS), so `ParaAudioManager.gd` shifts `pitch_scale` down (`~0.76–0.84`) for male voices. When you replace male files with real male voices, set `pitch_scale = 1.0` for male playback in `ParaAudioManager.gd`.
- **Pronunciation Cleanup**: All scripts below use clear, natural everyday Bangla words (removed mispronounced loanwords/conjuncts like `হোয়াইট-ওয়াশ`, `ভয়`, `কিস্তিমাত`, `পাউডার`, `এক`, `স্ম্যাশ`, `ফ্লাডলাইট`, `বিবি-কিউ`, `গ্র্যান্ড`, `গোল্ডেন`, `প্যাকেট`).

---

## 1. Player Orders (Tong Tea Stall & Mudir Dokan)
Played by `ParaAudioManager.play_order_voice(item_id)`.

| File Path | Speaker / Gender | Exact Bangla Text |
|---|---|---|
| `audio/order_dudh_cha_male.wav` | Player (Male) | ওই মামা, গরম দুধ চা দিন তো! |
| `audio/order_dudh_cha_female.wav` | Player (Female) | ওই মামা, গরম দুধ চা দিন তো! |
| `audio/order_lal_cha_male.wav` | Player (Male) | ওই মামা, গরম লাল চা দিন তো! |
| `audio/order_lal_cha_female.wav` | Player (Female) | ওই মামা, গরম লাল চা দিন তো! |
| `audio/order_malai_cha_male.wav` | Player (Male) | ওই মামা, মালাই চা দিন তো! |
| `audio/order_malai_cha_female.wav` | Player (Female) | ওই মামা, মালাই চা দিন তো! |
| `audio/order_singara_male.wav` | Player (Male) | ওই মামা, গরম গরম সিঙ্গারা দিন তো! |
| `audio/order_singara_female.wav` | Player (Female) | ওই মামা, গরম গরম সিঙ্গারা দিন তো! |
| `audio/order_mango_juice.wav` | Player (M/F) | ওই মামা, ঠান্ডা আমের শরবত দিন তো! |
| `audio/order_chanachur.wav` | Player (M/F) | ওই মামা, মজার ঝাল চানাচুর দিন তো! |
| `audio/order_biscuit.wav` | Player (M/F) | ওই মামা, মজার মিষ্টি বিস্কুট দিন তো! |
| `audio/order_firework.wav` | Player (M/F) | ওই মামা, ছাদে ফোটানোর জন্য রঙিন আতশবাজি দিন তো! |

---

## 2. Fish Marketplace Bargaining & No-Fish Exit (`পাড়ার মাছের বাজার`)
Played by `ParaAudioManager.play_market_voice(gender, kind)` and `play_no_fish_voice()`.

| File Path | Speaker / Gender | Moment | Exact Bangla Text |
|---|---|---|---|
| `audio/market_m_offer.wav` | Buyer (Male) | Initial offer | চমৎকার! পুকুরের তাজা মাছ দেখছি! কম দামে দেবে নাকি ভাই? |
| `audio/market_f_offer.wav` | Buyer (Female) | Initial offer | মাছটা তো দারুণ তাজা লাগছে! কম দামে দাও না ভাই, নিচ্ছি! |
| `audio/market_seller_ask.wav` | Player (M/F) | Bargaining ask | পুকুরের তাজা মাছ, দামটা আরেকটু বাড়িয়ে দিন! |
| `audio/market_m_raise.wav` | Buyer (Male) | Raises bid | আচ্ছা ঠিক আছে, তোমার কথা রাখলাম! দাম বাড়িয়ে দিচ্ছি, এবার দিয়ে দাও! |
| `audio/market_f_raise.wav` | Buyer (Female) | Raises bid | আচ্ছা ঠিক আছে, আরেকটু বেশি দিচ্ছি! এবার রাজি হয়ে দিয়ে দাও! |
| `audio/market_m_deal.wav` | Buyer (Male) | Deal closed | দারুণ মাছ পেলাম! আজকে বাসায় মজার মাছ ভাজা হবে, ধন্যবাদ ভাই! |
| `audio/market_f_deal.wav` | Buyer (Female) | Deal closed | খুব ভালো মাছ পেলাম! আজকে দুপুরে মজার রান্না হবে, ধন্যবাদ! |
| `audio/market_m_walk.wav` | Buyer (Male) | Walks away | ওরে বাবা, এত বেশি দাম! থাক ভাই, আমি পরে আবার আসবো! |
| `audio/market_f_walk.wav` | Buyer (Female) | Walks away | এত বেশি দামে তো নেওয়া যাবে না! থাক, আমি অন্য দোকান দেখে আসি! |
| `audio/market_no_fish.wav` | Player (M/F) | No fish left | আর মাছ নেই বিক্রির জন্য, পুকুর থেকে ধরে আনি! |

---

## 2B. Rooftop Fireworks Launch & Empty Stock (`ছাদের আতশবাজি মঞ্চ`)
Played by `ParaAudioManager.play_firework_voice(kind)`.

| File Path | Speaker / Gender | Moment | Exact Bangla Text |
|---|---|---|---|
| `audio/fw_launch_rocket.wav` | Player (M/F) | Launches আকাশ রকেট | চমৎকার! আকাশ রকেট উড়ে গেছে, কী সুন্দর লাল আলোর বলয়! |
| `audio/fw_launch_star.wav` | Player (M/F) | Launches রঙিন তারা-বাজি | দারুণ! রঙিন তারা-বাজি আকাশে সোনালি ঝর্ণার মতো ঝরছে! |
| `audio/fw_launch_grand.wav` | Player (M/F) | Launches রাজকীয় আতশবাজি | অসাধারণ! রাজকীয় আতশবাজিতে পুরো আকাশ আলোয় ভরে গেল! |
| `audio/fw_empty.wav` | Player (M/F) | Out of stock | এই আতশবাজি শেষ হয়ে গেছে, মুদির দোকান থেকে আরও কিনে আনি! |

---

## 3. Early Game-Exit Teases (All Mini-Games)
Played by `ParaAudioManager.play_exit_tease(opponent_gender, speaker_name)`.

| File Path | Speaker / Gender | Exact Bangla Text |
|---|---|---|
| `audio/exit_m_1.wav` | Opponent (Male) — 1 | আরে খেলবে না তো বললেই পারতে, হারার আগেই হেরে গেলে! |
| `audio/exit_m_2.wav` | Opponent (Male) — 2 | কী ব্যাপার ভাই, আগেই হাল ছেড়ে পালাচ্ছো নাকি? খেলাটা তো শেষ করে যাও! |
| `audio/exit_m_3.wav` | Opponent (Male) — 3 | হা হা! চা খেয়ে শক্তি নিয়ে আবার এসো, আজকে কিন্তু আমিই জিততাম! |
| `audio/exit_f_1.wav` | Opponent (Female) — 1 | আরে খেলবে না তো বললেই পারতে, হারার আগেই হেরে গেলে! |
| `audio/exit_f_2.wav` | Opponent (Female) — 2 | ওমা, এত তাড়াতাড়ি হার মেনে নিলে? সাহস থাকলে আরেকবার বসো! |
| `audio/exit_f_3.wav` | Opponent (Female) — 3 | কী হলো, খেলা ছেড়ে পালাচ্ছো কেন? সবাই কিন্তু দেখে ফেললো! |

---

## 4. Neighbor Proximity Conversations (`ParaNeighborsManager.gd`)
Played when walking near neighbors on the street, rooftop, pond, indoor playzone, or badminton court.

| File Path | Character(s) & Gender | Exact Bangla Text |
|---|---|---|
| `audio/talk_mama_1.wav` | বল্টু মামা (Male) | আরে ভাতিজা, গরম দুধ চা আর মুচমুচে সিঙ্গারা নামলো মাত্র! দেবে নাকি? |
| `audio/talk_mama_2.wav` | বল্টু মামা / মিষ্টি রিনা খালা | গরমে ঠান্ডা আমের শরবত খেয়ে দেখো, মনটা জুড়িয়ে যাবে! |
| `audio/talk_mudir_1.wav` | মিষ্টি রিনা খালা (Female) | মুদির দোকানে নতুন আমের শরবত, ঝাল চানাচুর আর আতশবাজি এসেছে! দেখে যাও! |
| `audio/talk_carrom_1.wav` | বাজপাখি রাশেদ / ইমরান (Male) | আরে ভাই, আজকে ক্যারমে আমিই জিতবো! আসো খেলি! |
| `audio/talk_carrom_2.wav` | বাজপাখি রাশেদ / ইমরান (Male) | টং ঘরের ক্যারম বোর্ড সুন্দর করে সাজানো আছে, চলো দারুণ খেলি! |
| `audio/talk_ludo_1.wav` | জামদানি মিতা আপু / সাদিয়া (Female) | ছাদে দারুণ বাতাস বইছে! চারজনে মিলে লুডু আড্ডা শুরু করি চলো! |
| `audio/talk_ludo_2.wav` | জামদানি মিতা আপু / সাদিয়া (Female) | আমার ভাগ্য আজকে দারুণ ভালো, সাহস থাকলে লুডু খেলতে বসো! |
| `audio/talk_chess_1.wav` | দাবা মাস্টার আরিফ (Male) | দাবা হলো বুদ্ধির খেলা! ছাদের দাবা বোর্ডে আমার সাথে খেলবে নাকি? |
| `audio/talk_chess_2.wav` | দাবা মাস্টার আরিফ (Male) | দেখি তোমার রাজাকে আটকানোর বুদ্ধি কেমন, এসো দাবা টেবিলে বসি! |
| `audio/talk_shapludo_1.wav` | গানের তানিয়া (Female) | ছাদের এই পাশে সাপ-লুডু বোর্ড পাতা আছে! চলো মজা করে সাপ-লুডু খেলি! |
| `audio/talk_shologuti_1.wav` | শান্ত কবির (Male) | ষোল গুটি বাংলার সেরা বুদ্ধির খেলা! এসো আমার সাথে গুটি চালো! |
| `audio/talk_shologuti_2.wav` | শান্ত কবির (Male) | দক্ষিণ ছাদে ষোল গুটির বোর্ড সাজানো আছে, চলো জম্পেশ খেলি! |
| `audio/talk_fireworks_1.wav` | আতশবাজি মায়া (Female) | ছাদের মঞ্চ থেকে রঙিন আতশবাজি ওড়াবে নাকি? আকাশটা আলোয় ভরে যাবে! |
| `audio/talk_fireworks_2.wav` | আতশবাজি মায়া (Female) | মুদির দোকান থেকে রঙিন আতশবাজি এনেছো তো? চলো আকাশে ওড়াই! |
| `audio/talk_bbq_1.wav` | বারবিকিউ ফাহিম (Male) | ছাদে গরম গরম ঝলসানো কাবাব হচ্ছে! এসো, মজা করে খেয়ে দেখো! |
| `audio/talk_party_1.wav` | ফাহিম (Male) / তানিয়া (Female) | ছাদে আজকে দারুণ উৎসব চলছে! গান-বাজনা আর আড্ডা দারুণ জমে উঠেছে! |
| `audio/talk_fish_1.wav` | রফিক চাচা / জসিম (Male) | পুকুরে আজকে বড় বড় রুই আর সোনালি মাছ ভেসে উঠেছে! বড়শি ফেলো! |
| `audio/talk_fish_2.wav` | রফিক চাচা / জসিম (Male) | আহ, পুকুর ঘাটের বাতাসটা কী চমৎকার! চলো টাটকা মাছ ধরি! |
| `audio/talk_badminton_1.wav` | তানভীর (Male) / নুসরাত (Female) | সন্ধ্যার আলো জ্বলে উঠেছে! আজকে জোরে শট মেরে মাঠ কাঁপিয়ে দেবো, চলো খেলি! |
| `audio/talk_badminton_2.wav` | নুসরাত (Female) / তানভীর (Male) | হাতে ব্যাডমিন্টন ব্যাট নাও, শীতের সন্ধ্যায় না খেললে আড্ডা জমে না! |

---

## 5. Fallback Gameplay Invitations (`invite_*.wav`)

| File Path | Category | Exact Bangla Text |
|---|---|---|
| `audio/invite_carrom.wav` | Carrom | টং ঘরের ভেতরে চলো, মজা করে ক্যারম খেলি! |
| `audio/invite_ludo.wav` | Ludo | ছাদে দারুণ বাতাস বইছে, চলো সবাই মিলে লুডু খেলি! |
| `audio/invite_chess.wav` | Chess | ছাদে দাবা বোর্ড সাজানো আছে, আমার সাথে দাবা খেলবে নাকি? |
| `audio/invite_fishing.wav` | Fishing | পাড়ার পুকুরে বড় রুই মাছ উঠেছে, চলো বড়শি দিয়ে মাছ ধরি! |
| `audio/invite_badminton.wav` | Badminton | সন্ধ্যা হয়ে গেছে, চলো ব্যাডমিন্টন মাঠে দারুণ খেলি! |
| `audio/invite_juice.wav` | Juice / Tea | গরম লাগছে নাকি? টং ঘরে এসে ঠান্ডা আমের শরবত আর দুধ চা খাও! |

---

## 6. Street Animals SFX (`sfx_dog_bark_*.wav`, `sfx_cat_meow_*.wav`)
Played by `ParaAudioManager._on_animal_touched()` when approaching or bumping street dogs and cats. Replace with real recordings anytime!

| File Path | Sound Description |
|---|---|
| `audio/sfx_dog_bark_1.wav` | Street dog energetic double bark ("Gheu! Gheu!") |
| `audio/sfx_dog_bark_2.wav` | Street dog excited triple alert bark |
| `audio/sfx_cat_meow_1.wav` | Neighborhood cat warm trill meow ("Mrr-ee-aa-oow") |
| `audio/sfx_cat_meow_2.wav` | Cute curious rising-falling cat meow ("Mee-ow?") |

---

## 7. Badminton Sideline Crowd Cheers (`cheer_*.wav`)
Played by `ParaAudioManager.play_crowd_cheer()` when scoring points or hitting great shots on the Badminton Court.

| File Path | Speaker / Gender | Exact Bangla Text |
|---|---|---|
| `audio/cheer_m_1.wav` | Spectator (Male) | শাবাশ ভাই! দারুণ খেলেছো, চালিয়ে যাও! |
| `audio/cheer_f_1.wav` | Spectator (Female) | দারুণ শট! আজকে তুমিই জিতবে, চালিয়ে যাও! |
| `audio/cheer_m_2.wav` | Spectator (Male) | চমৎকার পয়েন্ট! পাড়ার খেলা দারুণ জমে উঠেছে! |
