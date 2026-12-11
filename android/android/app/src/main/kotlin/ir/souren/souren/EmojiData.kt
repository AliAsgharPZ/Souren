package ir.souren.souren

/** Emoji catalogue for the keyboard's emoji panel, grouped the way the
 *  Samsung panel groups them: Smileys, People, Animals, Food, Travel,
 *  Activities, Objects, Symbols, Flags. Search keywords are English
 *  plus common Persian words for the most-used entries. */
object EmojiData {

    data class Category(val icon: String, val name: String, val items: List<String>)

    private fun e(s: String): List<String> = s.split(' ').filter { it.isNotEmpty() }

    val categories: List<Category> = listOf(
        Category("😀", "لبخندها", e(
            "😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 🫠 😉 😊 😇 🥰 😍 🤩 😘 😗 😚 😙 🥲 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🫢 🫣 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🫥 😶‍🌫️ 😏 😒 🙄 😬 🤥 🫨 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 🥶 🥴 😵 😵‍💫 🤯 🤠 🥳 🥸 😎 🤓 🧐 😕 🫤 😟 🙁 ☹️ 😮 😯 😲 😳 🥺 🥹 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 😩 😫 🥱 😤 😡 😠 🤬 😈 👿 💀 ☠️ 💩 🤡 👹 👺 👻 👽 👾 🤖"
        )),
        Category("🙂", "چهره و مردم", e(
            "👋 🤚 🖐️ ✋ 🖖 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 🖕 👇 ☝️ 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 🫶 👐 🤲 🤝 🙏 ✍️ 💅 🤳 💪 🦾 🦿 🦵 🦶 👂 🦻 👃 🧠 🫀 🫁 🦷 🦴 👀 👁️ 👅 👄 🫦 👶 👧 🧒 👦 👩 🧑 👨 👱 👵 🧓 👴 👲 🧕 👳 👮 👷 💂 🕵️ 👩‍⚕️ 🧑‍⚕️ 👨‍⚕️ 👩‍🌾 🧑‍🌾 👨‍🌾 👩‍🍳 🧑‍🍳 👨‍🍳 👩‍🎓 🧑‍🎓 👨‍🎓 👩‍🏫 🧑‍🏫 👨‍🏫 👩‍⚖️ 🧑‍⚖️ 👨‍⚖️ 👩‍💻 🧑‍💻 👨‍💻 👩‍🎤 🧑‍🎤 👨‍🎤 👩‍🎨 🧑‍🎨 👨‍🎨 👩‍✈️ 🧑‍✈️ 👨‍✈️ 👩‍🚀 🧑‍🚀 👨‍🚀 🦸 🦹 🧙 🧚 🧛 🧜 🧝 🧞 🧟 💆 💇 🚶 🧍 🧎 🏃 💃 🕺 🕴️ 👯 👭 👫 👬 💏 💑 👪 👨‍👩‍👧 👨‍👩‍👧‍👦 👨‍👩‍👦‍👦 👨‍👩‍👧‍👧 👩‍👩‍👦 👩‍👩‍👧 👩‍👩‍👧‍👦 👩‍👩‍👦‍👦 👩‍👩‍👧‍👧 👨‍👨‍👦 👨‍👨‍👧 👨‍👨‍👧‍👦 👨‍👨‍👦‍👦 👨‍👨‍👧‍👧 👩‍👦 👩‍👧 👩‍👧‍👦 👩‍👦‍👦 👨‍👦 👨‍👧 👨‍👧‍👦 👨‍👦‍👦"
        )),
        Category("🐶", "جانوران و طبیعت", e(
            "🐶 🐱 🐭 🐹 🐰 🦊 🦝 🐻 🐼 🦩 🦤 🦢 🦜 🐢 🦎 🐙 🦑 🦐 🦞 🦀 🐡 🐠 🐟 🐬 🐳 🐋 🦈 🪼 🐊 🐅 🐆 🦓 🫏 🦍 🦧 🐘 🦛 🦏 🐪 🐫 🦒 🦘 🦬 🐃 🐂 🐄 🐎 🐖 🐏 🐑 🦙 🐐 🦌 🐕 🐩 🦮 🐕‍🦺 🐈 🐈‍⬛ 🪶 🐓 🦃 🕊️ 🦅 🦆 🦢 🦉 🦩 🦚 🦜 🐸 🐊 🐢 🦎 🐍 🐲 🐉 🦕 🦖 🐳 🐋 🐬 🐟 🐠 🐡 🦈 🐙 🐚 🪸 🪼 🦋 🐌 🐞 🐜 🪰 🪱 🐝 🪲 🐛 🦗 🕷️ 🕸️ 🦂 🦟 🪳 🌸 💮 🪷 🏵️ 🌹 🥀 🌺 🌻 🌼 🌷 🪻 🌱 🪴 🌲 🌳 🌴 🌵 🌾 🌿 ☘️ 🍀 🍁 🍂 🍃 🪹 🪺 🍄"
        )),
        Category("🍔", "خوراکی", e(
            "🍇 🍈 🍉 🍊 🍋 🍋‍🟩 🍌 🍍 🥭 🍎 🍏 🍐 🍑 🍒 🍓 🫐 🥝 🍅 🫒 🥥 🥑 🍆 🥔 🥕 🌽 🌶️ 🫑 🥒 🥬 🥦 🧄 🧅 🥜 🫘 🌰 🫚 🫛 🍄‍🟫 🍞 🥐 🥖 🫓 🥨 🥯 🥞 🧇 🧀 🍖 🍗 🥩 🥓 🍔 🍟 🍕 🌭 🥪 🌮 🌯 🫔 🥙 🧆 🥚 🍳 🥘 🍲 🫕 🥣 🥗 🍿 🧈 🧂 🥫 🍱 🍘 🍙 🍚 🍛 🍜 🍝 🍠 🍢 🍣 🍤 🍥 🥮 🍡 🥟 🥠 🥡 🦀 🦞 🦐 🦑 🦪 🍦 🍧 🍨 🍩 🍪 🎂 🍰 🧁 🥧 🍫 🍬 🍭 🍮 🍯 🍼 🥛 ☕ 🫖 🍵 🍶 🍾 🍷 🍸 🍹 🍺 🍻 🥂 🥃 🫗 🥤 🧋 🧃 🧉 🧊 🥢 🍽️ 🍴 🥄 🔪 🏺"
        )),
        Category("🚗", "سفر و مکان‌ها", e(
            "🚗 🚕 🚙 🚌 🚎 🏎️ 🚓 🚑 🚒 🚐 🛻 🚚 🚛 🚜 🦯 🦽 🦼 🛴 🚲 🛵 🏍️ 🛺 🚨 🚔 🚍 🚘 🚖 🛞 🚂 🚃 🚄 🚅 🚆 🚇 🚈 🚉 ✈️ 🛫 🛬 🛩️ 🪂 💺 🚁 🛸 🚀 🛶 ⛵ 🚤 🛥️ 🛳️ ⛴️ 🚢 ⚓ 🪝 ⛽ 🚧 🚦 🚥 🗺️ 🗿 🗽 🗼 🏰 🏯 🏟️ 🎡 🎢 🎠 ⛲ ⛱️ 🏖️ 🏝️ 🏜️ 🌋 ⛰️ 🏔️ 🗻 🏕️ 🏠 🏡 🏘️ 🏚️ 🏗️ 🏭 🏢 🏬 🏣 🏤 🏥 🏦 🏨 🏪 🏫 🏩 💒 🏛️ ⛪ 🕌 🕍 🛕 🕋 ⛩️ 🛤️ 🛣️ 🗾 🎑 🌅 🌄 🌠 🎇 🎆 🌇 🌆 🏙️ 🌃 🌌 🌉 🌁"
        )),
        Category("⚽", "فعالیت‌ها", e(
            "⚽ 🏀 🏈 ⚾ 🥎 🎾 🏐 🏉 🥏 🎱 🪀 🏓 🏸 🏒 🏑 🥍 🏏 ⛳ 🪁 🏹 🎣 🤿 🥊 🥋 🎽 🛹 ⛷️ 🏂 🪂 🏋️ 🤸 🤼 🤾 🏌️ 🏇 🧘 🏄 🏊 🚣 🧗 🚵 🚴 🏆 🥇 🥈 🥉 🏅 🎖️ 🏵️ 🎗️ 🎫 🎟️ 🎭 🎨 🎬 🎤 🎧 🎼 🎹 🥁 🪘 🎷 🎺 🪗 🎸 🪕 🎻 🎲 ♟️ 🎯 🎳 🎮 🎰 🧩 🏎️ 🏍️ 🎪 🎡 🎢 🎠 🎭 🖼️ 🎨 🧵 🪡 🧶"
        )),
        Category("💡", "اشیاء", e(
            "⌚ 📱 💻 ⌨️ 🖥️ 🖨️ 🖱️ 🕹️ 💾 💿 📀 📷 📸 📹 🎥 📞 ☎️ 📺 📻 🎙️ 🎚️ 🎛️ 🧭 ⏰ ⏱️ ⏲️ 🕰️ ⏳ ⌛ 🔋 🪫 🔌 💡 🔦 🕯️ 🪔 🧯 🛢️ 💸 💵 💴 💶 💷 💰 💳 🪙 💎 ⚖️ 🪜 🧰 🔧 🔨 ⚒️ 🛠️ ⛏️ 🔩 ⚙️ 🪤 🧱 ⛓️ 🧲 🔫 💣 🧨 🪓 🔪 🗡️ ⚔️ 🛡️ 🚬 ⚰️ 🪦 ⚱️ 🏺 🔮 📿 🧿 🪬 💈 ⚗️ 🔭 🔬 🕳️ 💊 💉 🩸 🧬 🦠 🧫 🧪 🌡️ 🧹 🪣 🧺 🧻 🚽 🚿 🛁 🛀 🧼 🪥 🪒 🧽 🪣 🗝️ 🔑 🔐 🔒 🔓 🛋️ 🛏️ 🛌 🧸 🪆 🖼️ 🪞 🪟 🛍️ 🛒 🎁 🎈 🎏 🎀 🪄 🪅 🎊 🎉 🎎 🏮 🎐 🧧 ✉️ 📩 📨 📧 💌 📥 📤 📦 🏷️ 📪 📫 📬 📭 📮 📜 📃 📄 📑 🧾 📊 📈 📉 🗒️ 🗓️ 📆 📅 🗑️ 📇 🗃️ 🗳️ 🗄️ 🗂️ 🔖 📌 📍 ✂️ 🖊️ 🖋️ ✒️ 🖌️ 🖍️ 📝 ✏️ 🔍 🔎 🔏 🔐 🔑"
        )),
        Category("❤️", "نمادها", e(
            "❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 ☮️ ✝️ ☪️ 🕉️ ☸️ ✡️ 🔯 🕎 ☯️ ☦️ 🛐 ⛎ ♈ ♉ ♊ ♋ ♌ ♍ ♎ ♏ ♐ ♑ ♒ ♓ 🆔 ⚛️ 🉑 ☢️ ☣️ 📴 📳 🈶 🈚 🈸 🈺 🈷️ ✴️ 🆚 💮 🉐 ㊙️ ㊗️ 🈴 🈵 🈹 🈲 🅰️ 🅱️ 🆎 🆑 🅾️ 🆘 ❌ ⭕ 🛑 ⛔ 📛 🚫 💯 💢 ♨️ 🚷 🚯 🚳 🚱 🔞 📵 🚭 ❗ ❕ ❓ ❔ ‼️ ⁉️ 🔅 🔆 ⚠️ 🚸 🔱 ⚜️ 🔰 ♻️ ✅ 🈯 💹 ❇️ ✳️ ❎ 🌐 💠 Ⓜ️ 🌀 💤 🏧 🚾 ♿ 🅿️ 🛗 🈳 🈂️ 🛂 🛃 🛄 🛅 ⚕️ ♟️ 🚹 🚺 🚼 🚻 🚮 🎦 📶 📳 📴 0️⃣ 1️⃣ 2️⃣ 3️⃣ 4️⃣ 5️⃣ 6️⃣ 7️⃣ 8️⃣ 9️⃣ 🔟"
        )),
        Category("🏳️", "پرچم‌ها", e(
            "🏳️ 🏴 🏴‍☠️ 🏁 🚩 🎌 🇮🇷 🇹🇷 🇦🇪 🇸🇦 🇮🇶 🇦🇫 🇵🇰 🇮🇳 🇨🇳 🇯🇵 🇰🇷 🇬🇧 🇺🇸 🇫🇷 🇩🇪 🇮🇹 🇪🇸 🇵🇹 🇷🇺 🇺🇦 🇨🇦 🇧🇷 🇦🇷 🇲🇽 🇦🇺 🇪🇬 🇿🇦 🇳🇬 🇰🇪 🇲🇦 🇩🇿 🇹🇳 🇱🇾 🇸🇩 🇪🇹 🇸🇴 🇮🇩 🇲🇾 🇸🇬 🇹🇭 🇻🇳 🇵🇭 🇧🇩 🇱🇰 🇳🇵 🇲🇲 🇰🇭 🇱🇦 🇹🇼 🇭🇰 🇲🇳 🇰🇿 🇺🇿 🇹🇲 🇹🇯 🇰🇬 🇦🇿 🇬🇪 🇦🇲 🇧🇾 🇵🇱 🇳🇱 🇧🇪 🇨🇭 🇦🇹 🇨🇿 🇸🇰 🇭🇺 🇷🇴 🇧🇬 🇬🇷 🇸🇪 🇳🇴 🇩🇰 🇫🇮 🇮🇪 🇮🇸 🇪🇪 🇱🇻 🇱🇹 🇭🇷 🇷🇸 🇧🇦 🇲🇪 🇦🇱 🇲🇰 🇸🇮 🇲🇩 🇨🇾 🇲🇹 🇵🇸 🇱🇧 🇸🇾 🇯🇴 🇰🇼 🇶🇦 🇧🇭 🇴🇲 🇾🇪"
        )),
    )

    /** Emojis that take a skin-tone modifier on long-press. */
    val toneSet: Set<String> = setOf(
        "👋", "🤚", "🖐️", "✋", "🖖", "👌", "🤌", "🤏", "✌️", "🤞", "🫰", "🤟", "🤘", "🤙",
        "👈", "👉", "👆", "🖕", "👇", "☝️", "👍", "👎", "✊", "👊", "🤛", "🤜", "👏", "🙌",
        "🫶", "👐", "🤲", "🤝", "🙏", "✍️", "💅", "🤳", "💪", "👂", "🦻", "👃", "👶", "👧",
        "🧒", "👦", "👩", "🧑", "👨", "👱", "👵", "🧓", "👴", "👮", "👷", "💂", "🕵️", "💆", "💇",
        "🚶", "🧍", "🧎", "🏃", "💃", "🕺", "🏋️", "🤸", "🤾", "🏌️", "🏇", "🧘", "🏄", "🏊", "🚣", "🧗", "🚵", "🚴"
    )
    val tones: List<String> = listOf("🏻", "🏼", "🏽", "🏾", "🏿")

    /** Search keywords: English + a few Persian words for common items. */
    val keywords: Map<String, String> = mapOf(
        "😀" to "grin smile happy \u062e\u0646\u062f\u0647 \u0644\u0628\u062e\u0646\u062f", "😂" to "joy laugh tears \u062e\u0646\u062f\u0647 \u06af\u0631\u06cc\u0647",
        "🤣" to "rofl laugh \u062e\u0646\u062f\u0647", "😍" to "heart eyes love \u0639\u0634\u0642",
        "🥰" to "love hearts \u0639\u0634\u0642 \u0645\u062d\u0628\u062a", "😘" to "kiss \u0628\u0648\u0633", "😎" to "cool sunglasses \u0639\u06cc\u0646\u06a9",
        "🤔" to "think \u0641\u06a9\u0631", "😴" to "sleep \u062e\u0648\u0627\u0628", "😷" to "mask sick \u0645\u0627\u0633\u06a9",
        "🥺" to "pleading cute", "😭" to "cry sob \u06af\u0631\u06cc\u0647", "😡" to "angry mad \u0639\u0635\u0628\u0627\u0646\u06cc",
        "🤯" to "mind blown explode", "🥳" to "party \u062c\u0634\u0646", "👍" to "thumbs up ok like \u067e\u0633\u0646\u062f",
        "👎" to "thumbs down dislike", "🙏" to "pray please thanks \u062f\u0639\u0627 \u062e\u0648\u0627\u0647\u0634",
        "👏" to "clap \u062f\u0633\u062a \u0632\u062f\u0646 \u062a\u0634\u0648\u06cc\u0642", "💪" to "muscle strong \u0642\u0648\u06cc \u0628\u0627\u0632\u0648",
        "👋" to "wave hi bye \u0633\u0644\u0627\u0645 \u062e\u062f\u0627\u062d\u0627\u0641\u0638", "❤️" to "heart love red \u0642\u0644\u0628 \u0639\u0634\u0642",
        "💔" to "broken heart \u0642\u0644\u0628 \u0634\u06a9\u0633\u062a\u0647", "🔥" to "fire hot \u0622\u062a\u0634",
        "✨" to "sparkles star \u062f\u0631\u062e\u0634\u0634", "🎉" to "party tada \u062c\u0634\u0646",
        "🎂" to "birthday cake \u06a9\u06cc\u06a9 \u062a\u0648\u0644\u062f", "🎁" to "gift present \u0647\u062f\u06cc\u0647 \u06a9\u0627\u062f\u0648",
        "⚽" to "football soccer \u0641\u0648\u062a\u0628\u0627\u0644 \u062a\u0648\u067e", "🏀" to "basketball \u0628\u0633\u06a9\u062a\u0628\u0627\u0644",
        "🚗" to "car automobile \u0645\u0627\u0634\u06cc\u0646 \u062e\u0648\u062f\u0631\u0648", "✈️" to "airplane flight \u0647\u0648\u0627\u067e\u06cc\u0645\u0627 \u067e\u0631\u0648\u0627\u0632",
        "🏠" to "house home \u062e\u0627\u0646\u0647", "📱" to "phone mobile \u06af\u0648\u0634\u06cc \u0645\u0648\u0628\u0627\u06cc\u0644",
        "💻" to "laptop computer \u0631\u0627\u06cc\u0627\u0646\u0647 \u0644\u067e‌\u062a\u0627\u067e", "📷" to "camera \u062f\u0648\u0631\u0628\u06cc\u0646",
        "☕" to "coffee \u0642\u0647\u0648\u0647", "🍵" to "tea \u0686\u0627\u06cc", "🍕" to "pizza \u067e\u06cc\u062a\u0632\u0627",
        "🍔" to "burger hamburger \u0647\u0645\u0628\u0631\u06af\u0631", "🍟" to "fries \u0633\u06cc\u0628‌\u0632\u0645\u06cc\u0646\u06cc",
        "🍎" to "apple \u0633\u06cc\u0628", "🍌" to "banana \u0645\u0648\u0632", "🍇" to "grapes \u0627\u0646\u06af\u0648\u0631",
        "🍓" to "strawberry \u062a\u0648\u062a‌\u0641\u0631\u0646\u06af\u06cc", "🌹" to "rose flower \u06af\u0644 \u0631\u0632",
        "🌸" to "blossom flower \u06af\u0644 \u0634\u06a9\u0648\u0641\u0647", "☀️" to "sun sunny \u062e\u0648\u0631\u0634\u06cc\u062f \u0622\u0641\u062a\u0627\u0628",
        "🌙" to "moon night \u0645\u0627\u0647 \u0634\u0628", "⭐" to "star \u0633\u062a\u0627\u0631\u0647", "🌧️" to "rain \u0628\u0627\u0631\u0627\u0646",
        "❄️" to "snow winter \u0628\u0631\u0641 \u0632\u0645\u0633\u062a\u0627\u0646", "🐶" to "dog \u0633\u06af", "🐱" to "cat \u06af\u0631\u0628\u0647",
        "🐴" to "horse \u0627\u0633\u0628", "🐦" to "bird \u067e\u0631\u0646\u062f\u0647", "🦋" to "butterfly \u067e\u0631\u0648\u0627\u0646\u0647",
        "🐝" to "bee \u0632\u0646\u0628\u0648\u0631", "💰" to "money bag \u067e\u0648\u0644", "💎" to "gem diamond \u0627\u0644\u0645\u0627\u0633",
        "⏰" to "alarm clock \u0633\u0627\u0639\u062a", "🔑" to "key \u06a9\u0644\u06cc\u062f", "💡" to "idea bulb \u0644\u0627\u0645\u067e \u0627\u06cc\u062f\u0647",
        "📚" to "books \u06a9\u062a\u0627\u0628", "✏️" to "pencil \u0645\u062f\u0627\u062f", "🎵" to "music note \u0645\u0648\u0633\u06cc\u0642\u06cc",
        "🎸" to "guitar \u06af\u06cc\u062a\u0627\u0631", "⚽" to "football \u0641\u0648\u062a\u0628\u0627\u0644", "🏆" to "trophy cup \u062c\u0627\u0645",
        "🥇" to "gold medal \u0637\u0644\u0627 \u0645\u062f\u0627\u0644", "🚀" to "rocket \u0645\u0648\u0634\u06a9", "⚓" to "anchor \u0644\u0646\u06af\u0631",
        "🏖️" to "beach \u0633\u0627\u062d\u0644", "🎄" to "christmas tree \u062f\u0631\u062e\u062a", "👻" to "ghost \u0631\u0648\u062d",
        "🤖" to "robot \u0631\u0628\u0627\u062a", "👽" to "alien \u0641\u0636\u0627\u06cc\u06cc", "💀" to "skull \u062c\u0645\u062c\u0645\u0647",
        "🐪" to "camel \u0634\u062a\u0631", "🐘" to "elephant \u0641\u06cc\u0644", "🦁" to "lion \u0634\u06cc\u0631",
        "🐸" to "frog \u0642\u0648\u0631\u0628\u0627\u063a\u0647", "🌶️" to "pepper \u0641\u0644\u0641\u0644", "🥕" to "carrot \u0647\u0648\u06cc\u062c",
        "🍿" to "popcorn \u067e\u0627\u067e‌\u06a9\u0648\u0631\u0646", "🥐" to "croissant \u06a9\u0631\u0648\u0633\u0627\u0646", "🧀" to "cheese \u067e\u0646\u06cc\u0631",
        "🍩" to "donut \u062f\u0648\u0646\u0627\u062a", "🍦" to "ice cream \u0628\u0633\u062a\u0646\u06cc", "🥛" to "milk \u0634\u06cc\u0631",
        "🍷" to "wine \u0634\u0631\u0627\u0628", "🍺" to "beer \u0622\u0628\u062c\u0648", "🔪" to "knife \u0686\u0627\u0642\u0648",
        "🗡️" to "dagger \u062e\u0646\u062c\u0631", "🛡️" to "shield \u0633\u067e\u0631", "⚔️" to "swords \u0634\u0645\u0634\u06cc\u0631",
        "🇮🇷" to "iran flag \u067e\u0631\u0686\u0645 \u0627\u06cc\u0631\u0627\u0646"
    )

    fun search(query: String): List<String> {
        val q = query.trim().lowercase()
        if (q.isEmpty()) return emptyList()
        val out = LinkedHashSet<String>()
        for (c in categories) for (item in c.items) {
            val kw = keywords[item]
            if (kw != null && kw.lowercase().split(' ').any { it.contains(q) || q.contains(it) && it.length > 2 }) {
                out.add(item)
            }
        }
        return out.toList()
    }
}
