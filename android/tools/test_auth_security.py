import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
WORKER = (ROOT.parent / "worker.js").read_text()
STORE = (ROOT / "lib" / "data" / "store.dart").read_text()
MAIN = (ROOT / "lib" / "main.dart").read_text()
WEB = (ROOT.parent / "script.js").read_text()
ADMIN_WEB = (ROOT.parent / "admin-script.js").read_text()
HTML = (ROOT.parent / "index.html").read_text()
KOTLIN = (ROOT / "android" / "app" / "src" / "main" / "kotlin" / "ir" / "souren" / "souren" / "MainActivity.kt").read_text()

class AccountSecurityTests(unittest.TestCase):
    def test_password_login_is_rate_limited_and_uses_dummy_hash_for_unknown_users(self):
        self.assertIn("login:attempt:", WORKER)
        self.assertIn("attempts >= 8", WORKER)
        self.assertIn("expirationTtl: 900", WORKER)
        self.assertIn("MDEyMzQ1Njc4OWFiY2RlZg==", WORKER)

    def test_password_changes_revoke_existing_sessions(self):
        self.assertIn("authVersion: Number(rec.authVersion || 0)", WORKER)
        self.assertIn("Number(data.authVersion || 0) !== Number(rec.authVersion || 0)", WORKER)
        self.assertIn("rec.authVersion = Number(rec.authVersion || 0) + 1", WORKER)
        self.assertIn("case '/api/auth/change-password'", WORKER)

    def test_password_reset_and_change_require_eight_characters(self):
        self.assertIn("password.length < 8", WORKER)
        self.assertIn("newPassword.length < 8", WORKER)

    def test_otp_login_is_wired_to_the_app(self):
        self.assertIn("purpose: 'login'", MAIN)
        self.assertIn("mode == 'loginOtp'", MAIN)
        self.assertIn("\u0648\u0631\u0648\u062f \u0628\u0627 \u06a9\u062f", MAIN)

    def test_website_has_otp_login_and_authenticated_password_change(self):
        self.assertIn("async function doLoginOtp", WEB)
        self.assertIn("purpose: 'login'", WEB)
        self.assertIn("/api/auth/change-password", WEB)
        self.assertIn('id="loginOtpForm"', HTML)
        self.assertIn('id="changePasswordPanel"', HTML)
        self.assertIn("password.length < 8", WEB)
        self.assertIn(r"if (!/^\d{6}$/.test(code))", WEB)

    def test_session_cookie_is_migrated_to_keystore_encryption(self):
        self.assertIn("readSecureString(_secureCookieKey)", STORE)
        self.assertIn("writeSecureString(_secureCookieKey", STORE)
        self.assertIn("deleteSecureString(_secureCookieKey)", STORE)
        self.assertIn('KeyStore.getInstance("AndroidKeyStore")', KOTLIN)
        self.assertIn('Cipher.getInstance("AES/GCM/NoPadding")', KOTLIN)

    def test_admin_passwords_are_worker_secret_backed_and_legacy_file_is_not_used(self):
        self.assertIn("env.ADMIN_CREDENTIALS", WORKER)
        self.assertIn("function validAdminUsername(username)", WORKER)
        self.assertIn("username.length >= 2", WORKER)
        self.assertIn("case '/api/admin/login'", WORKER)
        self.assertIn("case '/api/admin/logout'", WORKER)
        self.assertIn("admin:sess:", WORKER)
        self.assertIn("credentialVersion", WORKER)
        self.assertIn("adminCredentialVersion(env)", WORKER)
        self.assertIn("const ALLOWED_FILES = new Set(['dictionary.json'])", WORKER)
        self.assertNotIn("admins.json", WORKER)
        self.assertNotIn("a.password === password", WORKER)
        self.assertNotIn("admins.json", ADMIN_WEB)
        self.assertNotIn("password: currentAdmin", ADMIN_WEB)
        self.assertIn("/api/admin/login", ADMIN_WEB)
        self.assertIn("credentials", ADMIN_WEB)

    def test_ario_uses_bundled_dictionary_and_its_own_local_progress_only(self):
        self.assertIn("Dictionary.load(allowLocalUpdate: !widget.initialArioMode)", MAIN)
        self.assertIn("if (!widget.initialArioMode) _syncDictionary(d)", MAIN)
        self.assertIn("final ario = await SharedFiles.readJson('ario_learning.json')", MAIN)
        # Normal Souren preferences are strictly isolated from Ario startup.
        # The reads may fail independently, but all three must remain inside
        # the explicit non-Ario guard; Ario mode must never touch these files.
        favorites_declaration = MAIN.index("Map<String, dynamic>? fav;", MAIN.index("Future<void> _load()"))
        guard_start = MAIN.index("if (!widget.initialArioMode) {", favorites_declaration)
        guard_end = MAIN.index("if (!mounted) return;", guard_start)
        guarded_reads = MAIN[guard_start:guard_end]
        for filename in ("favorites.json", "liked.json", "learned.json"):
            read = f"SharedFiles.readJson('{filename}')"
            self.assertIn(read, guarded_reads)
            self.assertEqual(guarded_reads.count(read), 1, f"{filename} must be read exactly once inside the guarded startup block")
        self.assertIn("try { fav = await SharedFiles.readJson('favorites.json'); } catch (_) {}", guarded_reads)
        self.assertIn("try { lk = await SharedFiles.readJson('liked.json'); } catch (_) {}", guarded_reads)
        self.assertIn("try { learned = await SharedFiles.readJson('learned.json'); } catch (_) {}", guarded_reads)
        self.assertIn("allowLocalUpdate = true", STORE)
        self.assertIn("AccountApi.me(identityOnly: widget.initialArioMode)", MAIN)
        self.assertIn("/api/auth/me?scope=identity", STORE)
        self.assertIn("function publicUserForRequest(request, rec)", WORKER)
        self.assertIn("AccountApi.identityScope = true", MAIN)
        self.assertIn("if (identityScope && uri.path.startsWith('/api/auth/'))", STORE)
        self.assertIn("publicUserForRequest(request, s.rec)", WORKER)
        self.assertNotIn("user: publicUser(", WORKER)
        self.assertIn("function escapeAdminHtml(value)", ADMIN_WEB)
        self.assertIn("MAX_ADMIN_BODY_BYTES", WORKER)
        self.assertIn("reader.read()", WORKER)
    def test_internal_auth_errors_do_not_expose_exception_details(self):
        self.assertNotIn("detail: String((e && e.message)", WORKER)
        self.assertIn("\u062e\u0637\u0627\u06cc \u062f\u0627\u062e\u0644\u06cc \u0633\u0631\u0648\u06cc\u0633 \u062d\u0633\u0627\u0628", WORKER)

if __name__ == "__main__":
    unittest.main()
