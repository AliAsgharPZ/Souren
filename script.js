// ===== Souren website script (vanilla JavaScript, no dependencies) =====
// Dictionary data contract: { "dictionary": [ { "arabic": "...", "meanings": ["..."], "concept": "..." } ] }
// Load order: try the Worker API first, then the local dictionary.json file
// (the same file updated by the server-side admin panel).

const API_BASE = 'https://souren.aliasgharpanahizare.workers.dev';

let dictionary = [];
let currentWords = [];
let currentTitle = '';
let currentUser = null; // { username, displayName } when signed in

// ===== Persian digit formatting =====
function faNum(n) {
    const d = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return String(n).replace(/[0-9]/g, (c) => d[+c]).replace(/,/g, '٬');
}

// ===== Escape dictionary data for HTML =====
function esc(s) {
    return String(s == null ? '' : s)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
}

// ===== Use a fetch timeout so a stalled network cannot block initial rendering =====
async function fetchWithTimeout(url, options, timeoutMs) {
    const ms = typeof timeoutMs === 'number' ? timeoutMs : 12000;
    if (!('AbortController' in window)) return fetch(url, options);
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), ms);
    try {
        return await fetch(url, { ...(options || {}), signal: ctrl.signal });
    } finally {
        clearTimeout(timer);
    }
}

// ===== Call the Worker API =====
async function api(path, options) {
    const res = await fetchWithTimeout(API_BASE + path, {
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        ...(options || {})
    });
    let data = null;
    try { data = await res.json(); } catch (e) { /* Empty response body. */ }
    return { res, data };
}

// ===== Load the dictionary: Worker API, then local file =====
async function loadDictionary() {
    // 1) Worker API
    try {
        const r = await api('/api/dictionary');
        if (r.res.ok && r.data && Array.isArray(r.data.dictionary)) {
            dictionary = r.data.dictionary;
        }
    } catch (e) { /* Try the local fallback. */ }

    // 2) Local dictionary.json file
    if (!dictionary.length) {
        try {
            const res = await fetchWithTimeout('dictionary.json?' + Date.now());
            if (!res.ok) throw new Error('dictionary.json: ' + res.status);
            const data = await res.json();
            dictionary = data.dictionary || [];
        } catch (e) { /* Try the bundled sample data. */ }
    }

    // 3) A few sample entries to keep the page from appearing empty
    if (!dictionary.length) {
        dictionary = [
            { arabic: "كتاب", meanings: ["کتاب", "دفتر"], concept: "مجموعه‌ای از برگه‌ها" },
            { arabic: "مدرسة", meanings: ["مدرسه", "آموزشگاه"], concept: "محل آموزش" },
            { arabic: "طالب", meanings: ["دانش‌آموز", "محصل"], concept: "شخصی که به دنبال علم است" },
            { arabic: "معلم", meanings: ["معلم", "آموزگار"], concept: "کسی که علم را آموزش می‌دهد" },
            { arabic: "سلام", meanings: ["سلام", "درود", "صلح"], concept: "درود و تحیت" }
        ];
    }

    const countEl = document.getElementById('wordCount');
    if (countEl) countEl.textContent = faNum(dictionary.length);
    renderCurrent();
}

// ===== Arabic normalization (preserve the previous behavior) =====
function normalizeArabic(text) {
    const map = {
        '\u0643': '\u06a9', '\u064a': '\u06cc', '\u0629': '\u0647', '\u06c0': '\u0647\u0654', '\u0623': '\u0627', '\u0625': '\u0627', '\u0622': '\u0627',
        '\u0671': '\u0627', '\u0624': '\u0648', '\u0640': '',
        '\u064e': '', '\u064f': '', '\u0650': '', '\u0651': '', '\u0652': '', '\u064b': '', '\u064d': '', '\u064c': ''
    };
    return String(text || '').split('').map((ch) => map[ch] || ch).join('');
}

// ===== Smart search (preserve the previous scoring behavior) =====
function searchDictionary(query) {
    if (!query.trim()) return [];
    const q = query.trim();
    const qNorm = normalizeArabic(q);
    const results = [];

    for (let entry of dictionary) {
        let score = 0;
        const arabicNorm = normalizeArabic(entry.arabic);

        if (arabicNorm === qNorm) {
            score = 100;
        } else if (arabicNorm.includes(qNorm) || qNorm.includes(arabicNorm)) {
            score = 80;
        }

        if (score < 70) {
            for (let m of (entry.meanings || [])) {
                // Normalize consistently so "كتاب" also finds its Persian equivalent.
                const mNorm = normalizeArabic(m);
                if (qNorm && (mNorm.includes(qNorm) || qNorm.includes(mNorm))) {
                    score = 60;
                    break;
                }
            }
        }

        if (score < 50 && entry.concept) {
            if (qNorm && normalizeArabic(entry.concept).includes(qNorm)) {
                score = 30;
            }
        }

        if (score > 0) {
            results.push({ ...entry, score });
        }
    }

    results.sort((a, b) => b.score - a.score);
    return results;
}

// ===== Bookmarks =====
// When signed out, bookmarks stay in localStorage. After sign-in, they are read from the account
// and synchronized through PUT /api/auth/profile. Each item is the entry's Arabic headword.
let favorites = loadLocalFavorites();

function loadLocalFavorites() {
    try {
        const raw = localStorage.getItem('souren_favorites');
        const arr = raw ? JSON.parse(raw) : [];
        return Array.isArray(arr) ? arr.filter((x) => typeof x === 'string') : [];
    } catch (e) {
        return [];
    }
}

function saveLocalFavorites() {
    try { localStorage.setItem('souren_favorites', JSON.stringify(favorites)); } catch (e) {}
}

async function syncFavorites() {
    saveLocalFavorites();
    if (!currentUser) return;
    try {
        await api('/api/auth/profile', {
            method: 'PUT',
            body: JSON.stringify({ displayName: currentUser.displayName, favorites, likes })
        });
    } catch (e) { /* Keep the local copy and retry synchronization later. */ }
}

function isFavorite(word) {
    return favorites.includes(word.arabic);
}

async function toggleFavorite(word) {
    if (isFavorite(word)) {
        favorites = favorites.filter((w) => w !== word.arabic);
    } else {
        favorites.push(word.arabic);
    }
    await syncFavorites();
    refreshFavoriteUi(word);
}

function refreshFavoriteUi(word) {
    const btn = document.getElementById('favBtn');
    if (btn && btn.dataset.word === word.arabic) {
        paintFavBtn(btn, word);
    }
    updateRowUi(word);
}

// Update one word row in place without rebuilding the entire 552-row list:
// update that row's bookmark marker and like button.
function paintRowLikeBtn(btn, word) {
    btn.classList.toggle('active', isLiked(word));
    btn.innerHTML = HEART_SVG + (likeCount(word) ? '<span class="like-count">' + faNum(likeCount(word)) + '</span>' : '');
}

function updateRowUi(word) {
    if (!word || !currentWords) return;
    const idx = currentWords.findIndex((w) => w.arabic === word.arabic);
    if (idx < 0) return;
    const row = document.querySelector('.dict-row[data-index="' + idx + '"]');
    if (!row) return;
    const firstCell = row.firstElementChild;
    if (firstCell) {
        const badge = firstCell.querySelector('.row-fav');
        if (isFavorite(word) && !badge) {
            firstCell.insertAdjacentHTML('beforeend', '<span class="row-fav">' + BOOKMARK_SVG + '</span>');
        } else if (!isFavorite(word) && badge) {
            badge.remove();
        }
    }
    const likeBtn = row.querySelector('.row-like');
    if (likeBtn) paintRowLikeBtn(likeBtn, word);
}

// Update like-button states in all visible rows (for example, when shared counts
// arrive after the list has rendered), without rebuilding the rows.
function updateAllRowLikeUis() {
    document.querySelectorAll('.dict-row').forEach((row) => {
        const word = currentWords && currentWords[parseInt(row.dataset.index, 10)];
        if (!word) return;
        const likeBtn = row.querySelector('.row-like');
        if (likeBtn) paintRowLikeBtn(likeBtn, word);
    });
}

const BOOKMARK_SVG = '<svg width="17" height="17" viewBox="0 0 24 24" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3.5h12V21l-6-4.2L6 21Z"/></svg>';

function paintFavBtn(btn, word) {
    const active = isFavorite(word);
    btn.classList.toggle('active', active);
    btn.innerHTML = BOOKMARK_SVG + '<span>' + (active ? 'نشان‌شده' : 'نشان‌کردن') + '</span>';
}


// ===== Likes =====
// Like bookmarks, guest likes stay in localStorage and are merged after sign-in.
// Shared counts are read from GET /api/likes; a signed-in user's like is recorded
// with POST /api/likes (which also updates the shared count and the user's list)
// and is also synchronized through the likes field in PUT /api/auth/profile.
let likes = loadLocalLikes();
let likeCounts = {};

function loadLocalLikes() {
    try {
        const raw = localStorage.getItem('souren_likes');
        const arr = raw ? JSON.parse(raw) : [];
        return Array.isArray(arr) ? arr.filter((x) => typeof x === 'string') : [];
    } catch (e) {
        return [];
    }
}

function saveLocalLikes() {
    try { localStorage.setItem('souren_likes', JSON.stringify(likes)); } catch (e) {}
}

function isLiked(word) {
    return likes.includes(word.arabic);
}

function likeCount(word) {
    const n = likeCounts[word.arabic];
    return (typeof n === 'number' && n > 0) ? n : 0;
}

async function loadLikeCounts() {
    try {
        const { res, data } = await api('/api/likes');
        if (res.ok && data && data.counts && typeof data.counts === 'object') {
            likeCounts = data.counts;
            updateAllRowLikeUis();
        }
    } catch (e) { /* Continue without shared counts; counts remain zero. */ }
}

async function syncLikes() {
    saveLocalLikes();
    if (!currentUser) return;
    try {
        await api('/api/auth/profile', {
            method: 'PUT',
            body: JSON.stringify({ displayName: currentUser.displayName, favorites, likes })
        });
    } catch (e) { /* Keep the local copy. */ }
}

const HEART_SVG = '<svg width="17" height="17" viewBox="0 0 24 24" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20.7C6.4 17 3 13.6 3 9.9 3 7.2 5 5 7.7 5c1.7 0 3.3.9 4.3 2.4C13 5.9 14.6 5 16.3 5 19 5 21 7.2 21 9.9c0 3.7-3.4 7.1-9 10.8Z"/></svg>';

// Show the "session expired" message for likes only once.
let sessionExpiredNotified = false;

function askToLoginForLike() {
    switchAuthTab(false);
    showModal('authModal');
    showMsg('loginMsg', 'برای ثبت پسندِ همگانی، نخست وارد شوید. پسند شما روی همین دستگاه نگه داشته شد.', false);
}

async function toggleLike(word) {
    const likedNow = !isLiked(word);
    if (likedNow) {
        likes.push(word.arabic);
        likeCounts[word.arabic] = likeCount(word) + 1;
    } else {
        likes = likes.filter((w) => w !== word.arabic);
        likeCounts[word.arabic] = Math.max(0, likeCount(word) - 1);
    }
    saveLocalLikes();
    refreshLikeUi(word);
    if (!currentUser) return;
    try {
        const { res, data } = await api('/api/likes', {
            method: 'POST',
            body: JSON.stringify({ ar: word.arabic, liked: likedNow })
        });
        if (res.status === 401) {
            // The session expired: sign out gracefully so the user is not left appearing signed in,
            // and do not reopen the login modal on every heart tap; show the message only once.
            currentUser = null;
            updateAccountUi();
            if (!sessionExpiredNotified) {
                sessionExpiredNotified = true;
                askToLoginForLike();
            }
            return;
        }
        if (res.ok && data) {
            if (typeof data.count === 'number') likeCounts[word.arabic] = data.count;
            if (Array.isArray(data.likes)) {
                likes = data.likes;
                saveLocalLikes();
            }
            refreshLikeUi(word);
        }
    } catch (e) { /* Keep the local like and synchronize it after the next sign-in. */ }
}

function refreshLikeUi(word) {
    const btn = document.getElementById('likeBtn');
    if (btn && word && btn.dataset.word === word.arabic) {
        paintLikeBtn(btn, word);
    }
    updateRowUi(word);
}

function paintLikeBtn(btn, word) {
    const active = isLiked(word);
    const count = likeCount(word);
    btn.classList.toggle('active', active);
    btn.innerHTML = HEART_SVG + '<span>' + (active ? 'پسندیده' : 'پسند') + '</span>' +
        (count ? '<span class="like-count">' + faNum(count) + '</span>' : '');
}

// ===== Categories =====
// Data comes from the root categories.json (a copy of android/assets/db/categories.json):
// { "cats": { "health": ["Arabic headword", ...], ... } } — each key is an Arabic headword.
const CATEGORY_TITLES = {
    health: 'پزشکی و تندرستی',
    work: 'پیشه و کار',
    money: 'پول و بازار',
    edu: 'آموزش و دانش',
    lang: 'سخن و نوشتار',
    home: 'خانه و خانواده',
    nature: 'طبیعت و گیتی',
    faith: 'باور و آیین',
    state: 'کشور و داد',
    mind: 'دل و اندیشه',
    time: 'زمان و سنجش',
    travel: 'سفر و جابه‌جایی',
    general: 'همگانی'
};
const CATEGORY_ORDER = ['health', 'work', 'money', 'edu', 'lang', 'home', 'nature', 'faith', 'state', 'mind', 'time', 'travel'];

let categoryMap = null; // Map: Arabic headword (and its normalized form) to a Set of category keys
let activeCategory = 'all';
let currentQuery = '';

async function loadCategories() {
    try {
        const res = await fetchWithTimeout('categories.json');
        if (!res.ok) throw new Error('categories.json: ' + res.status);
        const data = await res.json();
        const cats = (data && data.cats) || {};
        const map = new Map();
        Object.keys(cats).forEach((key) => {
            (cats[key] || []).forEach((ar) => {
                [ar, normalizeArabic(ar)].forEach((k) => {
                    if (!map.has(k)) map.set(k, new Set());
                    map.get(k).add(key);
                });
            });
        });
        categoryMap = map;
    } catch (e) {
        categoryMap = null; /* If unavailable, only the "All" chip remains. */
    }
    renderCategoryChips();
    renderCurrent();
}

function wordCategories(word) {
    if (!categoryMap) return null;
    return categoryMap.get(word.arabic) || categoryMap.get(normalizeArabic(word.arabic)) || null;
}

function filterByCategory(words) {
    if (activeCategory === 'all' || !categoryMap) return words;
    if (activeCategory === 'general') {
        return words.filter((w) => !wordCategories(w));
    }
    return words.filter((w) => {
        const set = wordCategories(w);
        return set && set.has(activeCategory);
    });
}

function renderCategoryChips() {
    const wrap = document.getElementById('categoryChips');
    if (!wrap) return;
    const keys = categoryMap ? [...CATEGORY_ORDER, 'general'] : [];
    const all = [{ key: 'all', title: 'همه' },
        ...keys.map((k) => ({ key: k, title: CATEGORY_TITLES[k] || k }))];
    wrap.innerHTML = all.map((c) =>
        `<button type="button" class="cat-chip${activeCategory === c.key ? ' active' : ''}" data-cat="${esc(c.key)}">${esc(c.title)}</button>`
    ).join('');
    wrap.querySelectorAll('.cat-chip').forEach((chip) => {
        chip.addEventListener('click', () => {
            activeCategory = chip.dataset.cat || 'all';
            renderCategoryChips();
            renderCurrent();
            const listWrap = document.querySelector('.dict-list-wrap');
            if (listWrap) listWrap.scrollTop = 0;
        });
    });
}

// Render the current list while preserving the search query and category filter.
function renderCurrent() {
    const base = currentQuery.trim() ? searchDictionary(currentQuery) : dictionary;
    const title = currentQuery.trim() ? 'نتیجه‌های جستجو' : 'پرکاربردترین واژگان فارسی';
    renderList(filterByCategory(base), title);
}

// Re-render the current list after bookmark, like, or session changes while preserving scroll position.
function refreshListUi() {
    const listEl = document.getElementById('dictList');
    if (!listEl || !currentWords) return;
    const wrap = document.querySelector('.dict-list-wrap');
    const top = wrap ? wrap.scrollTop : 0;
    renderList(currentWords, currentTitle);
    const wrap2 = document.querySelector('.dict-list-wrap');
    if (wrap2) wrap2.scrollTop = top;
}


// ===== Render dictionary entries =====
// UI hierarchy: the Persian equivalent is larger and bolder; the Arabic headword is smaller and muted.
function meaningsHtml(meanings, mainClass) {
    if (!meanings || meanings.length === 0) return '';
    const parts = meanings.map((m, i) =>
        i === 0
            ? `<span>${esc(m)}</span>`
            : `<span class="fa-alt">، ${esc(m)}</span>`
    );
    return `<span class="${mainClass}">${parts.join('')}</span>`;
}

function renderList(words, title) {
    currentWords = words || [];
    if (title) currentTitle = title;
    const listEl = document.getElementById('dictList');
    const titleEl = document.getElementById('listTitle');
    if (!listEl) return;
    if (titleEl && title) titleEl.textContent = title;

    if (!currentWords.length) {
        listEl.innerHTML = '<div class="dict-empty">واژه‌ای پیدا نشد</div>';
        updateListMask();
        return;
    }

    // Animate row entry only on the initial render; subsequent renders (search,
    // filtering) must not flash the rows on every keystroke.
    const intro = !renderList._introPlayed;
    renderList._introPlayed = true;

    listEl.innerHTML = currentWords.map((item, i) => `
        <div class="dict-row${intro ? ' row-in' : ''}" role="listitem" data-index="${i}"${intro ? ` style="animation-delay:${Math.min(i, 12) * 30}ms"` : ''}>
            <span>${meaningsHtml(item.meanings, 'row-fa') || '<span class="row-none">برابر فارسی ثبت نشده</span>'}${isFavorite(item) ? `<span class="row-fav">${BOOKMARK_SVG}</span>` : ''}</span>
            <span class="row-side">
                <button type="button" class="row-like${isLiked(item) ? ' active' : ''}" data-like-index="${i}" aria-label="پسندِ ${esc(item.arabic)}" title="پسند">${HEART_SVG}${likeCount(item) ? `<span class="like-count">${faNum(likeCount(item))}</span>` : ''}</button>
                <span class="row-ar">${esc(item.arabic)}</span>
            </span>
        </div>
    `).join('');

    listEl.querySelectorAll('.dict-row').forEach((row) => {
        row.addEventListener('click', function () {
            const word = currentWords[parseInt(this.dataset.index, 10)];
            if (word) openModal(word);
        });
    });
    listEl.querySelectorAll('.row-like').forEach((btn) => {
        btn.addEventListener('click', function (e) {
            e.stopPropagation();
            const word = currentWords[parseInt(this.dataset.likeIndex, 10)];
            if (word) toggleLike(word);
        });
    });
    updateListMask();
}

// Edge fades are useful only when needed: fade the top edge after scrolling and
// the bottom edge while more content remains. At the top of a stationary list, the first row
// must remain fully visible.
function updateListMask() {
    const wrap = document.querySelector('.dict-list-wrap');
    if (!wrap) return;
    wrap.classList.toggle('fade-top', wrap.scrollTop > 4);
    wrap.classList.toggle('fade-bottom', wrap.scrollTop + wrap.clientHeight < wrap.scrollHeight - 4);
}

function initListMask() {
    const wrap = document.querySelector('.dict-list-wrap');
    if (wrap) wrap.addEventListener('scroll', updateListMask, { passive: true });
}

// ===== Modals =====
function showModal(id) {
    const m = document.getElementById(id);
    if (!m) return;
    m.style.display = 'block';
    m.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';
}

function hideModal(id) {
    const m = document.getElementById(id);
    if (!m) return;
    m.style.display = 'none';
    m.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
}

function openModal(word) {
    const modalBody = document.getElementById('modalBody');
    if (!modalBody) return;

    modalBody.innerHTML = `
        ${meaningsHtml(word.meanings, 'modal-fa') || `<div class="modal-fa">${esc(word.arabic)}</div>`}
        <div class="modal-ar">واژهٔ عربی: ${esc(word.arabic)}</div>
        ${word.concept ? `
            <div class="modal-concept">
                <strong>مفهوم</strong>
                ${esc(word.concept)}
            </div>
        ` : ''}
        <div class="modal-actions">
            <button class="fav-btn" id="favBtn" type="button" data-word="${esc(word.arabic)}"></button>
            <button class="fav-btn like-btn" id="likeBtn" type="button" data-word="${esc(word.arabic)}"></button>
        </div>
    `;

    const btn = document.getElementById('favBtn');
    paintFavBtn(btn, word);
    btn.addEventListener('click', () => toggleFavorite(word));
    const likeBtn = document.getElementById('likeBtn');
    paintLikeBtn(likeBtn, word);
    likeBtn.addEventListener('click', () => toggleLike(word));

    showModal('wordModal');
}

function closeModal() {
    hideModal('wordModal');
}

// ===== Search behavior =====
function performSearch() {
    const searchBox = document.getElementById('searchBox');
    currentQuery = searchBox ? searchBox.value : '';
    renderCurrent();
    const wrap = document.querySelector('.dict-list-wrap');
    if (wrap) wrap.scrollTop = 0;
}

// ===== User account =====
function showMsg(id, text, ok) {
    const el = document.getElementById(id);
    if (!el) return;
    el.textContent = text;
    el.className = 'form-msg ' + (ok ? 'success' : 'error');
    el.hidden = false;
}

function errText(data, fallback) {
    const code = data && typeof data.error === 'string' ? data.error : '';
    const messages = {
        email_service_not_configured: 'سرویس ارسال ایمیل هنوز روی Cloudflare Worker تنظیم نشده است.',
        server_error: 'خطای داخلی سرور؛ کمی بعد دوباره تلاش کنید.',
    };
    return messages[code] || code || fallback;
}

function updateAccountUi() {
    const out = document.getElementById('accountLoggedOut');
    const inn = document.getElementById('accountLoggedIn');
    const name = document.getElementById('navUserName');
    if (!out || !inn) return;
    if (currentUser) {
        out.hidden = true;
        inn.hidden = false;
        if (name) name.textContent = currentUser.displayName || currentUser.username;
    } else {
        out.hidden = false;
        inn.hidden = true;
        if (name) name.textContent = '';
    }
}

// Restore the session on load (the session cookie is read with credentials).
async function loadSession() {
    try {
        const { res, data } = await api('/api/auth/me');
        if (res.ok && data && data.user) {
            currentUser = { username: data.user.username, displayName: data.user.displayName, email: data.user.email || null, emailVerified: data.user.emailVerified === true, passwordSetupRequired: data.user.passwordSetupRequired === true };
            const serverFavs = Array.isArray(data.user.favorites) ? data.user.favorites : [];
            // Merge server bookmarks with the local copy so no entries are lost.
            favorites = [...new Set([...serverFavs, ...favorites])];
            saveLocalFavorites();
            const serverLikes = Array.isArray(data.user.likes) ? data.user.likes : [];
            const guestLikes = likes.filter((w) => !serverLikes.includes(w));
            likes = [...new Set([...serverLikes, ...likes])];
            saveLocalLikes();
            // Register guest likes missing from the server with POST so shared counts remain accurate;
            // then synchronize the final list with PUT.
            for (const ar of guestLikes) {
                try {
                    await api('/api/likes', {
                        method: 'POST',
                        body: JSON.stringify({ ar, liked: true })
                    });
                } catch (e) { /* Retry during the next synchronization. */ }
            }
            // If the merged set differs from the server, update the profile with PUT;
            // previously this happened only when a guest had likes,
            // so bookmark-only changes never reached the server.
            const mergedDiffers =
                favorites.length !== serverFavs.length ||
                favorites.some((w) => !serverFavs.includes(w)) ||
                likes.length !== serverLikes.length ||
                likes.some((w) => !serverLikes.includes(w));
            if (mergedDiffers) {
                await syncFavorites();
            }
            if (guestLikes.length) {
                loadLikeCounts();
            }
            // Bug B: after merging the session, re-render the current list so
            // bookmarks and likes appear immediately, while preserving the search state.
            if (dictionary.length) renderCurrent();
            else refreshListUi();
        }
    } catch (e) { /* Continue without a session. */ }
    updateAccountUi();
}

function afterAuth(user) {
    currentUser = { username: user.username, displayName: user.displayName, email: user.email || null, emailVerified: user.emailVerified === true, passwordSetupRequired: user.passwordSetupRequired === true };
    sessionExpiredNotified = false;
    updateAccountUi();
    // Reload the account bookmarks and merge them with the local copy.
    loadSession();
}

async function requestEmailOtp(email, purpose) {
    return api('/api/auth/request-otp', {
        method: 'POST',
        body: JSON.stringify({ email, purpose })
    });
}

async function requestResetOtp() {
    const email = document.getElementById('resetEmail').value.trim().toLowerCase();
    if (!email) return showMsg('resetMsg', 'ایمیل حساب را وارد کنید.', false);
    try {
        const { res, data } = await requestEmailOtp(email, 'reset');
        showMsg('resetMsg', res.ok
            ? 'اگر این ایمیل به حساب تأییدشده‌ای متصل باشد، کد بازیابی ارسال می‌شود.'
            : errText(data, 'ارسال کد ناموفق بود.'), res.ok);
    } catch (_) {
        showMsg('resetMsg', 'ارتباط با سرویس ایمیل برقرار نشد.', false);
    }
}

async function doResetPassword(e) {
    e.preventDefault();
    const email = document.getElementById('resetEmail').value.trim().toLowerCase();
    const code = document.getElementById('resetOtp').value.trim();
    const password = document.getElementById('resetPassword').value;
    if (password.length < 8) return showMsg('resetMsg', 'گذرواژه باید دست‌کم ۸ نویسه باشد.', false);
    try {
        const verified = await api('/api/auth/verify-otp', {
            method: 'POST',
            body: JSON.stringify({ email, code, purpose: 'reset' })
        });
        if (!verified.res.ok || !verified.data.passwordResetToken) {
            return showMsg('resetMsg', errText(verified.data, 'کد بازیابی معتبر نیست.'), false);
        }
        const changed = await api('/api/auth/reset-password', {
            method: 'POST',
            body: JSON.stringify({ email, password, passwordResetToken: verified.data.passwordResetToken })
        });
        if (changed.res.ok && changed.data.success) {
            if (changed.data.user) {
                afterAuth(changed.data.user);
                hideModal('authModal');
                openProfile();
                showMsg('profileMsg', 'گذرواژه تغییر کرد و نشست شما با گذرواژهٔ تازه تمدید شد.', true);
            } else {
                // Backward compatibility while the production Worker is being deployed.
                document.getElementById('loginUsername').value = email;
                document.getElementById('loginPassword').value = '';
                switchAuthTab(false);
                showMsg('loginMsg', 'گذرواژه تغییر کرد؛ اکنون با گذرواژهٔ تازه وارد شوید.', true);
            }
        } else {
            showMsg('resetMsg', errText(changed.data, 'تغییر گذرواژه انجام نشد.'), false);
        }
    } catch (_) {
        showMsg('resetMsg', 'خطا در ارتباط با سرویس حساب.', false);
    }
}

async function requestLoginOtp() {
    const email = document.getElementById('loginOtpEmail').value.trim().toLowerCase();
    if (!email) return showMsg('loginOtpMsg', 'ایمیل حساب را وارد کنید.', false);
    try {
        const { res, data } = await requestEmailOtp(email, 'login');
        showMsg('loginOtpMsg', res.ok
            ? 'اگر این ایمیل به حساب تأییدشده‌ای متصل باشد، کد ورود ارسال می‌شود.'
            : errText(data, 'ارسال کد ورود ناموفق بود.'), res.ok);
    } catch (_) {
        showMsg('loginOtpMsg', 'ارتباط با سرویس ایمیل برقرار نشد.', false);
    }
}

async function doLoginOtp(e) {
    e.preventDefault();
    const email = document.getElementById('loginOtpEmail').value.trim().toLowerCase();
    const code = document.getElementById('loginOtpCode').value.trim();
    if (!/^\d{6}$/.test(code)) return showMsg('loginOtpMsg', 'کد باید شش‌رقمی باشد.', false);
    try {
        const { res, data } = await api('/api/auth/verify-otp', {
            method: 'POST',
            body: JSON.stringify({ email, code, purpose: 'login' })
        });
        if (res.ok && data && data.user) {
            hideModal('authModal');
            afterAuth(data.user);
        } else {
            showMsg('loginOtpMsg', errText(data, 'ورود با کد ناموفق بود.'), false);
        }
    } catch (_) {
        showMsg('loginOtpMsg', 'خطا در ارتباط با سرویس حساب.', false);
    }
}

async function requestRegisterOtp() {
    const email = document.getElementById('registerEmail').value.trim().toLowerCase();
    if (!email) return showMsg('registerMsg', 'ایمیل را وارد کنید.', false);
    try {
        const { res, data } = await requestEmailOtp(email, 'register');
        showMsg('registerMsg', res.ok ? 'کد تأیید ارسال شد.' : errText(data, 'ارسال کد ناموفق بود.'), res.ok);
    } catch (_) {
        showMsg('registerMsg', 'ارتباط با سرویس ایمیل برقرار نشد.', false);
    }
}


async function requestProfileEmailOtp() {
    const email = document.getElementById('profileEmail').value.trim().toLowerCase();
    if (!email) return showMsg('profileMsg', 'ایمیل را وارد کنید.', false);
    try {
        const { res, data } = await requestEmailOtp(email, 'link');
        showMsg('profileMsg', res.ok ? 'کد تأیید به ایمیل ارسال شد.' : errText(data, 'ارسال کد ناموفق بود.'), res.ok);
    } catch (_) {
        showMsg('profileMsg', 'ارتباط با سرویس ایمیل برقرار نشد.', false);
    }
}

async function verifyProfileEmailOtp() {
    const email = document.getElementById('profileEmail').value.trim().toLowerCase();
    const code = document.getElementById('profileEmailOtp').value.trim();
    try {
        const { res, data } = await api('/api/auth/verify-otp', {
            method: 'POST',
            body: JSON.stringify({ email, code, purpose: 'link' })
        });
        if (res.ok && data.user) {
            currentUser = { username: data.user.username, displayName: data.user.displayName, email: data.user.email, emailVerified: data.user.emailVerified, passwordSetupRequired: data.user.passwordSetupRequired === true };
            document.getElementById('profileEmail').value = data.user.email || '';
            updateAccountUi();
            showMsg('profileMsg', 'ایمیل با موفقیت به حساب متصل شد.', true);
        } else {
            showMsg('profileMsg', errText(data, 'تأیید ایمیل ناموفق بود.'), false);
        }
    } catch (_) {
        showMsg('profileMsg', 'خطا در تأیید کد ایمیل.', false);
    }
}

async function doLogin(e) {
    e.preventDefault();
    const username = document.getElementById('loginUsername').value.trim();
    const password = document.getElementById('loginPassword').value;
    try {
        const { res, data } = await api('/api/auth/login', {
            method: 'POST',
            body: JSON.stringify({ username, password })
        });
        if (res.ok && data && data.user) {
            hideModal('authModal');
            afterAuth(data.user);
        } else {
            showMsg('loginMsg', errText(data, 'ورود ناموفق بود. نام کاربری، ایمیل و گذرواژه را بررسی کنید.'), false);
        }
    } catch (err) {
        showMsg('loginMsg', 'خطا در ارتباط با سرور. دوباره تلاش کنید.', false);
    }
}

async function doRegister(e) {
    e.preventDefault();
    const displayName = document.getElementById('registerDisplayName').value.trim();
    const username = document.getElementById('registerUsername').value.trim();
    const email = document.getElementById('registerEmail').value.trim().toLowerCase();
    const code = document.getElementById('registerOtp').value.trim();
    if (!/^[^\s]{3,24}$/.test(username)) {
        showMsg('registerMsg', 'نام کاربری باید ۳ تا ۲۴ نویسه و بدون فاصله باشد.', false);
        return;
    }
    try {
        const verified = await api('/api/auth/verify-otp', {
            method: 'POST',
            body: JSON.stringify({ email, code, purpose: 'register' })
        });
        if (!verified.res.ok || !verified.data.verificationToken) {
            showMsg('registerMsg', errText(verified.data, 'کد تأیید معتبر نیست.'), false);
            return;
        }
        const { res, data } = await api('/api/auth/register', {
            method: 'POST',
            body: JSON.stringify({
                username,
                displayName,
                email,
                emailVerificationToken: verified.data.verificationToken
            })
        });
        if ((res.status === 201 || res.ok) && data && data.user) {
            hideModal('authModal');
            afterAuth(data.user);
            if (data.passwordSetupRequired) {
                const profileMsg = document.getElementById('profileMsg');
                if (profileMsg) showMsg('profileMsg', 'حساب ساخته شد. برای ورودهای بعدی، از گزینهٔ بازیابی گذرواژه یک گذرواژه تعیین کنید.', true);
            }
        } else {
            showMsg('registerMsg', errText(data, 'ثبت‌نام ناموفق بود. دوباره تلاش کنید.'), false);
        }
    } catch (err) {
        showMsg('registerMsg', 'خطا در ارتباط با سرور. دوباره تلاش کنید.', false);
    }
}

async function doLogout() {
    try {
        await api('/api/auth/logout', { method: 'POST' });
    } catch (e) { /* Sign the user out even if a network error occurs. */ }
    currentUser = null;
    // Account data must not remain on this device, either in memory or in
    // localStorage; otherwise, the account's likes and bookmarks could remain visible and
    // be merged into the next account that signs in.
    favorites = [];
    likes = [];
    try {
        localStorage.removeItem('souren_favorites');
        localStorage.removeItem('souren_likes');
    } catch (e) {}
    sessionExpiredNotified = false;
    updateAccountUi();
    hideModal('profileModal');
    refreshListUi();
}

function openProfile() {
    if (!currentUser) return;
    const passwordButton = document.getElementById('changePasswordToggleBtn');
    if (passwordButton) passwordButton.textContent = currentUser.passwordSetupRequired ? 'تنظیم گذرواژه' : 'تغییر گذرواژه';
    const passwordPanel = document.getElementById('changePasswordPanel');
    if (passwordPanel) passwordPanel.hidden = true;
    document.getElementById('profileUsername').value = currentUser.username;
    document.getElementById('profileDisplayName').value = currentUser.displayName || '';
    const profileEmail = document.getElementById('profileEmail');
    if (profileEmail) profileEmail.value = currentUser.email || '';
    document.getElementById('profileFavCount').textContent = faNum(favorites.length);
    const likeCountEl = document.getElementById('profileLikeCount');
    if (likeCountEl) likeCountEl.textContent = faNum(likes.length);
    const msg = document.getElementById('profileMsg');
    if (msg) {
        msg.hidden = true;
        if (currentUser.passwordSetupRequired) showMsg('profileMsg', 'برای ورودهای بعدی، با گزینهٔ بازیابی گذرواژه یک گذرواژه تعیین کنید.', true);
    }
    showModal('profileModal');
}

async function doChangePassword() {
    if (!currentUser) return;
    const currentPassword = document.getElementById('currentAccountPassword').value;
    const newPassword = document.getElementById('newAccountPassword').value;
    if (newPassword.length < 8) return showMsg('changePasswordMsg', 'گذرواژهٔ تازه باید دست‌کم ۸ نویسه باشد.', false);
    try {
        const { res, data } = await api('/api/auth/change-password', {
            method: 'POST',
            body: JSON.stringify({ currentPassword, newPassword })
        });
        if (res.ok && data && data.success && data.user) {
            afterAuth(data.user);
            document.getElementById('currentAccountPassword').value = '';
            document.getElementById('newAccountPassword').value = '';
            document.getElementById('changePasswordPanel').hidden = true;
            showMsg('profileMsg', 'گذرواژه تغییر کرد؛ نشست‌های قبلی حساب باطل شدند.', true);
        } else {
            showMsg('changePasswordMsg', errText(data, 'تغییر گذرواژه ناموفق بود.'), false);
        }
    } catch (_) {
        showMsg('changePasswordMsg', 'خطا در ارتباط با سرویس حساب.', false);
    }
}

async function saveProfile(e) {
    e.preventDefault();
    if (!currentUser) return;
    const displayName = document.getElementById('profileDisplayName').value.trim();
    try {
        const { res, data } = await api('/api/auth/profile', {
            method: 'PUT',
            body: JSON.stringify({ displayName, favorites, likes })
        });
        if (res.ok && data && data.user) {
            currentUser = { username: data.user.username, displayName: data.user.displayName, email: data.user.email || null, emailVerified: data.user.emailVerified === true, passwordSetupRequired: data.user.passwordSetupRequired === true };
            updateAccountUi();
            showMsg('profileMsg', 'پروفایل ذخیره شد.', true);
        } else {
            showMsg('profileMsg', errText(data, 'ذخیرهٔ پروفایل ناموفق بود.'), false);
        }
    } catch (err) {
        showMsg('profileMsg', 'خطا در ارتباط با سرور. دوباره تلاش کنید.', false);
    }
}

function switchAuthTab(register) {
    document.getElementById('tabLogin').classList.toggle('active', !register);
    document.getElementById('tabRegister').classList.toggle('active', register);
    document.getElementById('loginForm').hidden = register;
    document.getElementById('loginOtpForm').hidden = true;
    document.getElementById('registerForm').hidden = !register;
    document.getElementById('resetForm').hidden = true;
}

function initAuth() {
    const openBtn = document.getElementById('authOpenBtn');
    if (openBtn) {
        openBtn.addEventListener('click', () => {
            switchAuthTab(false);
            showModal('authModal');
        });
    }
    const tabLogin = document.getElementById('tabLogin');
    const tabRegister = document.getElementById('tabRegister');
    if (tabLogin) tabLogin.addEventListener('click', () => switchAuthTab(false));
    if (tabRegister) tabRegister.addEventListener('click', () => switchAuthTab(true));
    document.getElementById('loginOtpToggleBtn')?.addEventListener('click', () => {
        document.getElementById('loginForm').hidden = true;
        document.getElementById('loginOtpForm').hidden = false;
        document.getElementById('registerForm').hidden = true;
        document.getElementById('resetForm').hidden = true;
    });
    document.getElementById('loginPasswordToggleBtn')?.addEventListener('click', () => switchAuthTab(false));

    const loginForm = document.getElementById('loginForm');
    const registerForm = document.getElementById('registerForm');
    const loginOtpForm = document.getElementById('loginOtpForm');
    document.getElementById('requestLoginOtpBtn')?.addEventListener('click', requestLoginOtp);
    if (loginOtpForm) loginOtpForm.addEventListener('submit', doLoginOtp);
    document.getElementById('forgotPasswordBtn')?.addEventListener('click', () => {
        document.getElementById('resetEmail').value = document.getElementById('loginUsername').value.includes('@')
            ? document.getElementById('loginUsername').value.trim() : '';
        document.getElementById('loginForm').hidden = true;
        document.getElementById('registerForm').hidden = true;
        document.getElementById('resetForm').hidden = false;
    });
    document.getElementById('backToLoginBtn')?.addEventListener('click', () => switchAuthTab(false));
    document.getElementById('requestResetOtpBtn')?.addEventListener('click', requestResetOtp);
    document.getElementById('requestRegisterOtpBtn')?.addEventListener('click', requestRegisterOtp);
    document.getElementById('requestProfileOtpBtn')?.addEventListener('click', requestProfileEmailOtp);
    document.getElementById('verifyProfileOtpBtn')?.addEventListener('click', verifyProfileEmailOtp);
    if (loginForm) loginForm.addEventListener('submit', doLogin);
    if (registerForm) registerForm.addEventListener('submit', doRegister);
    const resetForm = document.getElementById('resetForm');
    if (resetForm) resetForm.addEventListener('submit', doResetPassword);

    const profileBtn = document.getElementById('profileOpenBtn');
    if (profileBtn) profileBtn.addEventListener('click', openProfile);
    const logoutBtn = document.getElementById('logoutBtn');
    if (logoutBtn) logoutBtn.addEventListener('click', doLogout);
    const profileLogoutBtn = document.getElementById('profileLogoutBtn');
    if (profileLogoutBtn) profileLogoutBtn.addEventListener('click', doLogout);
    const profileForm = document.getElementById('profileForm');
    if (profileForm) profileForm.addEventListener('submit', saveProfile);
    document.getElementById('changePasswordToggleBtn')?.addEventListener('click', () => {
        if (!currentUser) return;
        if (currentUser.passwordSetupRequired) {
            document.getElementById('resetEmail').value = currentUser.email || '';
            hideModal('profileModal');
            document.getElementById('loginForm').hidden = true;
            document.getElementById('loginOtpForm').hidden = true;
            document.getElementById('registerForm').hidden = true;
            document.getElementById('resetForm').hidden = false;
            showModal('authModal');
            return;
        }
        document.getElementById('changePasswordPanel').hidden = !document.getElementById('changePasswordPanel').hidden;
        document.getElementById('changePasswordMsg').hidden = true;
    });
    document.getElementById('savePasswordBtn')?.addEventListener('click', doChangePassword);

    document.querySelectorAll('[data-close-auth]').forEach((b) =>
        b.addEventListener('click', () => hideModal('authModal')));
    document.querySelectorAll('[data-close-profile]').forEach((b) =>
        b.addEventListener('click', () => hideModal('profileModal')));
    ['authModal', 'profileModal'].forEach((id) => {
        const m = document.getElementById(id);
        if (m) {
            m.addEventListener('click', function (e) {
                if (e.target === this) hideModal(id);
            });
        }
    });
}

// ===== Reveal sections smoothly while scrolling =====
function initReveal() {
    const items = document.querySelectorAll('.reveal');
    if (!('IntersectionObserver' in window)) {
        items.forEach((el) => el.classList.add('visible'));
        return;
    }
    const io = new IntersectionObserver((entries) => {
        entries.forEach((e) => {
            if (e.isIntersecting) {
                e.target.classList.add('visible');
                io.unobserve(e.target);
            }
        });
    }, { threshold: 0.12 });
    items.forEach((el) => io.observe(el));
}

// ===== Highlight the current section link in the navigation =====
function initNavSpy() {
    const links = document.querySelectorAll('.nav-link');
    if (!links.length || !('IntersectionObserver' in window)) return;
    const map = {};
    links.forEach((l) => { map[l.getAttribute('href')] = l; });
    const io = new IntersectionObserver((entries) => {
        entries.forEach((e) => {
            if (e.isIntersecting) {
                links.forEach((l) => l.classList.remove('active'));
                const link = map['#' + e.target.id];
                if (link) link.classList.add('active');
            }
        });
    }, { rootMargin: '-40% 0px -55% 0px' });
    ['home', 'dictionary', 'features', 'download'].forEach((id) => {
        const el = document.getElementById(id);
        if (el) io.observe(el);
    });
}

// ===== Find the latest APK from GitHub releases =====
// If this fails, the buttons retain their links to the releases page.
async function resolveLatestApk() {
    try {
        const res = await fetchWithTimeout('https://api.github.com/repos/AliAsgharPZ/Souren/releases/latest', null, 10000);
        if (!res.ok) return;
        const rel = await res.json();
        const asset = (rel.assets || []).find((a) => a.name && a.name.toLowerCase().endsWith('.apk'));
        if (asset && asset.browser_download_url) {
            document.querySelectorAll('.apk-btn').forEach((b) => {
                b.setAttribute('href', asset.browser_download_url);
            });
        }
        if (rel.tag_name) {
            const ver = 'نسخهٔ ' + faNum(String(rel.tag_name).replace(/^v/i, ''));
            const apkVersion = document.getElementById('apkVersion');
            if (apkVersion) apkVersion.textContent = '— ' + ver;
            const footerVersion = document.getElementById('footerVersion');
            if (footerVersion) footerVersion.textContent = 'نسخهٔ کنونی اندروید: ' + ver;
        }
    } catch (e) {
        /* Keep the fallback link to the releases page in place. */
    }
}

// ===== Event handlers =====
document.addEventListener('DOMContentLoaded', function () {
    window.__sourenBooted = true;
    initReveal();
    initNavSpy();
    initAuth();
    initListMask();

    // Attach listeners independently of data loading so typing in the
    // search box works immediately rather than waiting for the dictionary.
    const searchBox = document.getElementById('searchBox');
    const searchBtn = document.getElementById('searchBtn');

    if (searchBox) {
        searchBox.addEventListener('input', performSearch);
        searchBox.addEventListener('keydown', function (e) {
            if (e.key === 'Enter') {
                e.preventDefault();
                performSearch();
            }
        });
    }
    if (searchBtn) {
        searchBtn.addEventListener('click', performSearch);
    }

    const modal = document.getElementById('wordModal');
    const closeBtn = document.querySelector('#wordModal .close-modal');
    if (closeBtn) closeBtn.addEventListener('click', closeModal);
    if (modal) {
        modal.addEventListener('click', function (e) {
            if (e.target === this) closeModal();
        });
    }
    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') {
            closeModal();
            hideModal('authModal');
            hideModal('profileModal');
        }
    });

    // Load data; each view refreshes as soon as its data becomes available.
    renderCategoryChips();
    resolveLatestApk();
    loadSession();
    loadLikeCounts();
    loadDictionary();
    loadCategories();
});
