package ir.souren.souren

import android.content.Intent
import android.os.Build
import android.os.SystemClock
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.UiObject2
import androidx.test.uiautomator.Until
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.io.ByteArrayOutputStream
import java.io.File
import com.github.luben.zstd.Zstd

@RunWith(AndroidJUnit4::class)
class DeyAndroidRuntimeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val device = UiDevice.getInstance(instrumentation)
    private val evidenceDir: File by lazy {
        File(context.getExternalFilesDir(null), "dey-android-evidence").apply { mkdirs() }
    }

    @Test
    fun installAndRunDeyThroughRealSourenUi() {
        device.executeShellCommand("logcat -c")
        try {
            val launchIntent = context.packageManager.getLaunchIntentForPackage("ir.souren.souren")
            assertNotNull("The final Souren APK is not installed", launchIntent)
            launchIntent!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(launchIntent)

            val home = waitForText("پیشگاه", 180_000)
            if (home == null) {
                screenshot("00-home-not-loaded.png")
                val texts = hierarchyTexts()
                evidenceDir.resolve("hierarchy-texts.txt").writeText(texts)
                assertNotNull("Souren home did not load; visible texts: $texts", home)
            }
            screenshot("01-souren-home.png")

            // Download the real app Ganjoor corpus through Souren's own settings UI.
            tapText("پیکربندی", 30_000)
            val ganjoorTile = scrollToText("پایگاه آفلاین گنجور")
            if (ganjoorTile == null) {
                screenshot("02-settings-ganjoor-not-found.png")
                assertNotNull(
                    "Settings page did not open or Ganjoor tile not reached; visible texts: ${hierarchyTexts()}",
                    ganjoorTile
                )
            }
            val download = waitForText("دانلود", 20_000)
            assertNotNull("Ganjoor download action is missing", download)
            download!!.click()
            assertNotNull(
                "The app's real Ganjoor pack did not finish installing",
                waitForText("حذف", 12 * 60_000)
            )
            screenshot("02-ganjoor-installed.png")

            // Open Dey from the temporary floating button, not by starting DeyPage directly.
            tapText("پیشگاه", 20_000)
            val deyButton = waitForText("دی", 30_000)
            assertNotNull("The floating Dey button is not visible on Souren home", deyButton)
            deyButton!!.click()
            assertNotNull("Dey page did not open from the floating button", waitForText("مغز فارسی دِی", 30_000))
            screenshot("03-dey-page.png")

            val installButton = waitForText("دانلود و نصب مدل", 30_000)
            assertNotNull("Dey model install button is missing", installButton)
            installButton!!.click()
            // Installing Dey downloads the brain pack and the whole
            // Souren word database (1,117,282 words, 137,626,228
            // compressed bytes in three verified parts).
            assertNotNull(
                "Dey brain pack + full word database did not install through the Dey page",
                waitForTextContains("مدل نصب شده", 12 * 60_000)
            )
            screenshot("04-dey-model-installed.png")

            askAndVerify(
                query = "معنی صنعت چیست؟",
                expectedIntent = "meaning",
                expectedSlot = "صنعت",
                expectedTool = "souren_words.search_word",
                expectedAnswer = "116436",
                screenshotName = "05-industry-answer.png"
            )
            askAndVerify(
                query = "معنی علم چیست؟",
                expectedIntent = "meaning",
                expectedSlot = "علم",
                expectedTool = "souren_words.search_word",
                expectedAnswer = "123855",
                screenshotName = "06-science-answer.png"
            )
            // A different intent that must read the downloaded Ganjoor
            // pack itself on Android, not only the word database.
            askAndVerify(
                query = "شعری از حافظ بخوان",
                expectedIntent = "poem_by_poet",
                expectedSlot = "حافظ",
                expectedTool = "souren_ganjoor.poem_by_poet",
                expectedAnswer = "از حافظ",
                screenshotName = "07-hafez-poem-answer.png"
            )

            // Upgrade scenario: downgrade the real installed Ganjoor
            // index header to pre-format-1/schema-v3 (files/chunks and
            // the downloaded pack unchanged, as left by an older app
            // version), cut the network so no re-download can hide the
            // migration, and ask both a meaning question and a Ganjoor
            // poetry question. Dey must migrate the index from the same
            // downloaded pack and answer both from the full database;
            // no fallback or degraded answer is accepted.
            val expandedIndex = File(context.filesDir, "dey-ganjoor-index.json")
            assertTrue("Expanded Ganjoor index missing", expandedIndex.isFile)
            val downgraded = expandedIndex.readText()
                .replace(Regex(""""format"\s*:\s*1"""), "\"format\":0")
                .replace(Regex(""""schema_version"\s*:\s*\d+"""), "\"schema_version\":3")
            assertTrue(
                "Could not downgrade the Ganjoor index fixture",
                downgraded.contains("\"format\":0") &&
                    downgraded.contains("\"schema_version\":3")
            )
            File(context.filesDir, "souren-ganjoor-index.json.zst")
                .writeBytes(Zstd.compress(downgraded.toByteArray(Charsets.UTF_8)))
            try {
                device.executeShellCommand("svc wifi disable")
                device.executeShellCommand("svc data disable")
                askAndVerify(
                    query = "معنی صنعت چیست؟",
                    expectedIntent = "meaning",
                    expectedSlot = "صنعت",
                    expectedTool = "souren_words.search_word",
                    expectedAnswer = "116436",
                    screenshotName = "08-old-ganjoor-index-meaning.png",
                    occurrence = 2,
                    expectedGanjoorStatus = true
                )
                askAndVerify(
                    query = "شعری از حافظ بخوان",
                    expectedIntent = "poem_by_poet",
                    expectedSlot = "حافظ",
                    expectedTool = "souren_ganjoor.poem_by_poet",
                    expectedAnswer = "از حافظ",
                    screenshotName = "09-old-ganjoor-index-poem.png",
                    occurrence = 2,
                    expectedGanjoorStatus = true
                )
            } finally {
                device.executeShellCommand("svc wifi enable")
                device.executeShellCommand("svc data enable")
            }

            val logs = device.executeShellCommand("logcat -d -v time -s SourenDey")
            val allLogs = device.executeShellCommand("logcat -d -v time")
            assertFalse("A PlatformException appeared in Android logcat", allLogs.contains("PlatformException"))
            assertFalse("A Dey runtime error was logged", logs.contains("DEY_RUNTIME_FAILURE"))
            assertTrue("The model/database separation check was not logged", logs.contains("database_inside_pack=0"))
            assertTrue("Ganjoor data was not present in app storage", logs.contains("ganjoor_pack_bytes="))
            assertTrue("The Souren word database was not created", logs.contains("word_db_bytes=768765952"))
            assertTrue(
                "Dey did not run over the whole downloaded word database",
                logs.contains("WORD_DATABASE words=1117282 meanings=627234 bytes=768765952")
            )
            assertTrue(
                "The real Souren word id for صنعت was not in the model answer",
                logs.contains("آی‌دی واژه در دیتابیس سورن: 116436")
            )
            assertTrue("The derived app search index was not built", logs.contains("search_cache_bytes="))
            val cacheBytes = Regex("search_cache_bytes=(\\d+)").findAll(logs)
                .map { it.groupValues[1].toLong() }.maxOrNull() ?: Long.MAX_VALUE
            assertTrue(
                "Dey built a huge search cache on device: $cacheBytes bytes",
                cacheBytes < 120_000_000
            )
            evidenceDir.resolve("logcat-dey.txt").writeText(logs)
            evidenceDir.resolve("logcat-full.txt").writeText(allLogs)
            evidenceDir.resolve("device.txt").writeText(
                "DEVICE_MODEL=${Build.MODEL}\nANDROID_API=${Build.VERSION.SDK_INT}\n" +
                    "APP_ID=ir.souren.souren\nTEST=installAndRunDeyThroughRealSourenUi\n"
            )
        } finally {
            try {
                val logs = device.executeShellCommand("logcat -d -v time -s SourenDey")
                evidenceDir.resolve("logcat-dey-finally.txt").writeText(logs)
                evidenceDir.resolve("logcat-full-finally.txt")
                    .writeText(device.executeShellCommand("logcat -d -v time"))
                device.dumpWindowHierarchy(evidenceDir.resolve("window-hierarchy-finally.xml"))
                screenshot("99-finally.png")
            } catch (_: Exception) {
                // Keep the original UI/instrumentation failure as the test result.
            }
        }
    }

    private fun askAndVerify(query: String, expectedIntent: String, expectedSlot: String, expectedTool: String, expectedAnswer: String, screenshotName: String, occurrence: Int = 1, expectedGanjoorStatus: Boolean = false) {
        // A previous answer leaves the list scrolled to the bottom; return
        // to the top so the query field is on screen again.
        repeat(3) { swipe(down = true) }
        val editor = device.wait(Until.findObject(By.clazz("android.widget.EditText")), 30_000)
        assertNotNull("Dey query field is not available", editor)
        editor!!.click()
        editor.setText(query)
        tapText("پرسیدن از دی", 30_000)

        val deadline = SystemClock.elapsedRealtime() + 18 * 60_000
        var logs = ""
        while (SystemClock.elapsedRealtime() < deadline) {
            logs = device.executeShellCommand("logcat -d -s SourenDey")
            if (logs.split("MODEL_EXECUTED task=$query").size - 1 >= occurrence) break
            // Fail fast on a logged runtime error instead of waiting out
            // the full model-execution deadline.
            if (logs.contains("DEY_RUNTIME_FAILURE task=$query")) break
            SystemClock.sleep(1_000)
        }
        assertTrue("Dey model did not execute the Android query: $query\n$logs", logs.split("MODEL_EXECUTED task=$query").size - 1 >= occurrence)
        if (expectedGanjoorStatus) {
            assertTrue(
                "Ganjoor status was not logged for the old-index query\n$logs",
                logs.contains("GANJOOR_STATUS=migrated")
            )
            assertTrue(
                "Old-index migration detail was not logged\n$logs",
                logs.contains("مهاجرت")
            )
        }
        assertTrue("Unexpected Dey intent/slot for $query\n$logs", logs.contains("intent=$expectedIntent slot=$expectedSlot"))
        assertTrue("Dey did not call the expected Souren data tool for $query\n$logs", logs.contains(expectedTool))
        assertTrue("Dey did not return its model answer for $query\n$logs", logs.contains("MODEL_ANSWER=") && logs.contains(expectedAnswer))
        assertFalse("Fallback/local-search output was logged for $query", logs.contains("fallbackLookup") || logs.contains("جست‌وجوی محلی"))
        // Reveal the answer card appended below the ask button.
        repeat(2) { swipe(down = false) }
        assertNotNull(
            "The model answer is not visible in Dey UI for $query; visible texts: ${hierarchyTexts()}",
            waitForTextContains(expectedAnswer, 30_000)
        )
        screenshot(screenshotName)
    }

    private fun swipe(down: Boolean) {
        val width = device.displayWidth
        val height = device.displayHeight
        if (down) {
            device.swipe(width / 2, height / 3, width / 2, height * 4 / 5, 60)
        } else {
            device.swipe(width / 2, height * 4 / 5, width / 2, height / 3, 60)
        }
        SystemClock.sleep(400)
    }

    private fun tapText(text: String, timeout: Long) {
        val item = waitForText(text, timeout)
        assertNotNull("UI element not found: $text", item)
        item!!.click()
    }

    // Flutter semantics expose some labels (nav items, floating Dey button)
    // as content descriptions rather than text; accept either.
    private fun waitForText(text: String, timeout: Long): UiObject2? {
        val deadline = SystemClock.elapsedRealtime() + timeout
        while (SystemClock.elapsedRealtime() < deadline) {
            device.findObject(By.text(text))?.let { return it }
            device.findObject(By.desc(text))?.let { return it }
            SystemClock.sleep(250)
        }
        return device.findObject(By.text(text)) ?: device.findObject(By.desc(text))
    }

    private fun waitForTextContains(text: String, timeout: Long): UiObject2? {
        val deadline = SystemClock.elapsedRealtime() + timeout
        while (SystemClock.elapsedRealtime() < deadline) {
            device.findObject(By.textContains(text))?.let { return it }
            device.findObject(By.descContains(text))?.let { return it }
            SystemClock.sleep(250)
        }
        return device.findObject(By.textContains(text))
            ?: device.findObject(By.descContains(text))
    }

    private fun scrollToText(text: String): UiObject2? {
        // Flutter ListTile merges title/subtitle/trailing into one semantics
        // node exposed as a content description, not exact text; accept a
        // contains match on either text or description, as waitForText does.
        fun find(): UiObject2? =
            device.findObject(By.textContains(text))
                ?: device.findObject(By.descContains(text))
        repeat(20) {
            find()?.let { return it }
            val width = device.displayWidth
            val height = device.displayHeight
            device.swipe(width / 2, height * 4 / 5, width / 2, height / 3, 60)
            SystemClock.sleep(500)
        }
        return find()
    }

    private fun hierarchyTexts(): String {
        return try {
            val out = ByteArrayOutputStream()
            device.dumpWindowHierarchy(out)
            val xml = out.toString("UTF-8")
            evidenceDir.resolve("window-hierarchy.xml").writeText(xml)
            Regex("""(?:text|content-desc)="([^"]+)"""").findAll(xml)
                .map { it.groupValues[1] }.filter { it.isNotBlank() }
                .distinct().joinToString(" | ").take(900)
        } catch (e: Exception) {
            "hierarchy dump failed: ${e.javaClass.simpleName}: ${e.message}"
        }
    }

    private fun screenshot(name: String) {
        val file = evidenceDir.resolve(name)
        file.parentFile?.mkdirs()
        assertTrue("Could not capture emulator screenshot: $name", device.takeScreenshot(file))
    }
}
