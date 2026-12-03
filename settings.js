document.addEventListener('DOMContentLoaded', () => {
    const MAX_PINNED_GIFTS = 10;

    function notify(message, type) {
        const text = (message || '').toString().trim();
        if (!text) return;
        if (window.UI && typeof window.UI.toast === 'function') {
            window.UI.toast(text, { type: type || 'info' });
            return;
        }
    }

    function notifyKey(key, type) {
        if (window.UI && typeof window.UI.notifyKey === 'function') {
            window.UI.notifyKey(key, type || 'info');
            return;
        }
        notify((key || '').toString(), type);
    }

    function getApiBase() {
        const b = (window.API_BASE || '').toString().trim();
        return b;
    }

    function getLocalUserBySession() {
        const s = validateSession();
        if (!s || !s.userId) return null;
        try {
            const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
            const list = Array.isArray(users) ? users : [];
            return list.find(u => String(u.id) === String(s.userId)) || null;
        } catch {
            return null;
        }
    }

    function applyLocalAvatarOverride(user) {
        if (!user || !user.id) return user;
        try {
            const avatarDataUrl = localStorage.getItem(`tg_profile_avatar:${String(user.id)}`);
            return avatarDataUrl === null ? user : { ...user, avatarDataUrl: avatarDataUrl || null };
        } catch (error) {
            console.error('Failed to load saved avatar:', error);
            return user;
        }
    }

    function saveLocalAvatarOverride(user, avatarDataUrl) {
        if (!user || !user.id) throw new Error('Cannot save avatar without a user ID');
        localStorage.setItem(`tg_profile_avatar:${String(user.id)}`, avatarDataUrl || '');
    }

    function validateSession() {
        const sessionData = localStorage.getItem('telegramSession');
        if (!sessionData) return null;

        try {
            const session = JSON.parse(sessionData);
            const now = new Date();
            const expiresAt = new Date(session.expiresAt);

            if (now > expiresAt) {
                localStorage.removeItem('telegramSession');
                return null;
            }

            return session;
        } catch (error) {
            console.error('Session validation error:', error);
            localStorage.removeItem('telegramSession');
            return null;
        }
    }

    function getToken() {
        const s = validateSession();
        return s && s.token ? s.token : '';
    }

    async function apiFetch(url, options) {
        const token = getToken();
        const headers = { ...(options && options.headers ? options.headers : {}) };
        if (token) headers.Authorization = `Bearer ${token}`;
        if (!headers['Content-Type'] && options && options.body) headers['Content-Type'] = 'application/json';
        const fullUrl = `${getApiBase()}${url}`;
        const resp = await fetch(fullUrl, { ...(options || {}), headers });
        const data = await resp.json().catch(() => ({}));
        if (!resp.ok) {
            if (resp.status === 401 || resp.status === 403) {
                localStorage.removeItem('telegramSession');
            }
            const err = new Error((data && data.error) ? data.error : 'request_failed');
            err.status = resp.status;
            err.data = data;
            throw err;
        }
        return data;
    }

    async function getCurrentUser() {
        const token = getToken();
        if (!getApiBase()) {
            return applyLocalAvatarOverride(getLocalUserBySession());
        }
        if (!token) return null;
        try {
            const data = await apiFetch('/api/me');
            return applyLocalAvatarOverride(data.user || null);
        } catch {
            return applyLocalAvatarOverride(getLocalUserBySession());
        }
    }

    function updateCurrentUser(patch) {
        currentUser = { ...currentUser, ...(patch || {}) };
        return currentUser;
    }

    function logout() {
        localStorage.removeItem('telegramSession');
        window.location.href = 'auth.html';
    }

    function goBack() {
        window.location.href = 'index.html';
    }

    let currentUser = null;

    const avatarEl = document.getElementById('settings-avatar');
    const nameEl = document.getElementById('settings-name');
    const subtitleEl = document.getElementById('settings-subtitle');
    const menuEl = document.getElementById('settings-menu');
    const panelTitleEl = document.getElementById('settings-panel-title');
    const panelBodyEl = document.getElementById('settings-panel-body');

    const panelBackBtnEl = document.querySelector('.settings-panel-back-btn');

    function isMobileLayout() {
        return window.matchMedia('(max-width: 768px)').matches;
    }

    function setSettingsPanelOpen(open) {
        if (!isMobileLayout()) return;
        document.body.classList.toggle('is-settings-panel-open', !!open);
    }

    function syncPanelBackBtnVisibility() {
        if (!panelBackBtnEl) return;
        panelBackBtnEl.style.display = isMobileLayout() ? '' : 'none';
    }

    let displayName = '-';
    let displayUsername = '';
    let displaySubtitle = 'в сети';

    if (avatarEl) avatarEl.textContent = '?';
    if (nameEl) nameEl.textContent = displayName;
    if (subtitleEl) subtitleEl.textContent = displaySubtitle;

    const sectionTitles = {
        my_profile: 'Мой профиль',
        edit: 'Изменить профиль',
        appearance: 'Оформление',
        privacy: 'Конфиденциальность',
        notifications: 'Уведомления и звуки',
        storage: 'Данные и память',
        power: 'Энергосбережение',
        folders: 'Папки с чатами',
        devices: 'Устройства',
        language: 'Язык',
        advanced: 'Продвинутые настройки',
        stars: 'Звёзды Flux',
        fluxplus: 'FluxPlus+'
    };

    const privacyOptions = ['Все', 'Мои контакты', 'Никто'];
    function nextPrivacyValue(currentValue) {
        const idx = privacyOptions.findIndex(v => v.toLowerCase() === (currentValue || '').toString().toLowerCase());
        const nextIdx = idx === -1 ? 0 : (idx + 1) % privacyOptions.length;
        return privacyOptions[nextIdx];
    }

    function getStarsBalanceForUser(user) {
        const key = `tg_stars:${user.id}`;
        const balance = loadSetting(key, 0);
        return Number(balance) || 0;
    }

    function setStarsBalanceForUser(user, balance) {
        const key = `tg_stars:${user.id}`;
        saveSetting(key, Number(balance) || 0);
    }

    function formatStars(balance) {
        const num = Number(balance) || 0;
        return String(num);
    }

    function refreshStarsMenu() {
        const el = document.getElementById('stars-balance-menu');
        if (!el) return;
        el.textContent = formatStars(getStarsBalanceForUser(currentUser));
    }

    function getFluxPlusKeyForUser(user) {
        if (!user || !user.id) return null;
        return `tg_fluxplus:${String(user.id)}`;
    }

    function getFluxPlusState(user) {
        const key = getFluxPlusKeyForUser(user);
        if (!key) return { active: false, rewarded: false, tier: null };
        const raw = loadSetting(key, null);
        if (!raw || typeof raw !== 'object') return { active: false, rewarded: false, tier: null };
        const active = !!raw.active;
        const rewarded = !!raw.rewarded;
        const tierRaw = raw.tier !== undefined && raw.tier !== null ? String(raw.tier) : '';
        const tier = (tierRaw === 'go' || tierRaw === 'plus' || tierRaw === 'premium')
            ? tierRaw
            : (active ? 'plus' : null);
        return { active, rewarded, tier };
    }

    function setFluxPlusState(user, patch) {
        const key = getFluxPlusKeyForUser(user);
        if (!key) return;
        const prev = getFluxPlusState(user);
        const next = { ...prev, ...(patch || {}) };
        saveSetting(key, next);
    }

    function renderFluxPlusBadge() {
        const fallbackSvg = '<svg viewBox="0 0 24 24" width="18" height="18" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false"><path fill="#1d9bf0" d="M12 2.2c.7 0 1.3.4 1.6 1l1 1.9c.2.4.6.7 1 .8l2.1.6c.7.2 1.2.8 1.2 1.6v2.2c0 .4.2.8.5 1.1l1.5 1.5c.5.5.6 1.3.2 2l-1.1 1.9c-.2.4-.2.9 0 1.3l1.1 1.9c.4.6.3 1.5-.2 2l-1.5 1.5c-.3.3-.5.7-.5 1.1v2.2c0 .7-.5 1.4-1.2 1.6l-2.1.6c-.4.1-.8.4-1 .8l-1 1.9c-.3.6-.9 1-1.6 1s-1.3-.4-1.6-1l-1-1.9c-.2-.4-.6-.7-1-.8l-2.1-.6c-.7-.2-1.2-.8-1.2-1.6v-2.2c0-.4-.2-.8-.5-1.1L3 17.9c-.5-.5-.6-1.3-.2-2l1.1-1.9c.2-.4.2-.9 0-1.3L2.8 10.8c-.4-.6-.3-1.5.2-2L4.5 7.3c.3-.3.5-.7.5-1.1V4c0-.7.5-1.4 1.2-1.6l2.1-.6c.4-.1.8-.4 1-.8l1-1.9c.3-.6.9-1 1.6-1z"/><path fill="#ffffff" d="M10.2 15.6 7.5 12.9a1 1 0 0 1 1.4-1.4l1.9 1.9 4.8-4.8a1 1.1 0 0 1 1.4 1.4l-5.5 5.6a1 1 0 0 1-1.3 0z"/></svg>';
        return `<span class="tg-fluxplus-badge" aria-label="FluxPlus+"><img class="tg-fluxplus-badge-img" src="assets/fluxplus/image-removebg-preview.png" alt="" onerror="this.onerror=null; this.src='assets/fluxplus_badge.png'; this.onerror=function(){ this.outerHTML='${fallbackSvg}</span>`;
    }

    function getFluxPlanLabel(tier) {
        const t = (tier || '').toString();
        if (t === 'go') return 'Flux Go';
        if (t === 'premium') return 'Flux Premium';
        return 'Flux Plus';
    }

    function renderFluxPlusModal() {
        const st = getFluxPlusState(currentUser);
        const isActive = !!st.active;
        const activeTier = st && st.tier ? st.tier : null;

        const plans = [
            {
                tier: 'go',
                title: 'Flux Go',
                subtitle: 'Базовый премиум',
                features: [
                    '1 буст канала',
                    'Анимированные стикеры',
                    'Анимированные обои в чате'
                ]
            },
            {
                tier: 'plus',
                title: 'Flux Plus',
                subtitle: 'Расширенный премиум',
                features: [
                    '2 буста канала',
                    'Анимированные стикеры',
                    'Анимированные обои в чате',
                    'Истории',
                    'Увеличение объема загруженных файлов вплоть до 5 Гб',
                    '10 закреплённых чатов',
                    '2000 каналов',
                    'Перевод в реальном времени',
                    'Распознавание голоса'
                ]
            },
            {
                tier: 'premium',
                title: 'Flux Premium',
                subtitle: 'Максимальный премиум',
                features: [
                    '10 бустов каналов',
                    'Анимированные стикеры',
                    'Анимированные обои в чате',
                    'Истории',
                    'Увеличение объема загруженных файлов вплоть до 5 Гб',
                    '10 закреплённых чатов',
                    '2000 каналов',
                    'Перевод в реальном времени',
                    'Распознавание голоса'
                ]
            }
        ];

        const plansHtml = plans.map((p) => {
            const isCurrent = isActive && activeTier === p.tier;
            const btnText = isCurrent ? 'Подключено' : (isActive ? 'Переключить' : 'Подключить');
            const btnDisabled = isCurrent ? 'disabled' : '';
            const feats = (p.features || []).map(f => `<li>${escapeHtml(f)}</li>`).join('');
            const cls = `tg-fluxplus-plan${isCurrent ? ' is-active' : ''}`;
            return `
                <div class="${cls}">
                    <div class="tg-fluxplus-plan-head">
                        <div class="tg-fluxplus-plan-title">${escapeHtml(p.title)}</div>
                        <div class="tg-fluxplus-plan-sub">${escapeHtml(p.subtitle)}</div>
                    </div>
                    <ul class="tg-fluxplus-plan-features">${feats}</ul>
                    <button class="tg-fluxplus-plan-cta" type="button" data-action="fluxplus-subscribe" data-tier="${escapeHtml(p.tier)}" ${btnDisabled}>${escapeHtml(btnText)}</button>
                </div>
            `;
        }).join('');

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title"></div>
                <button class="tg-modal-close" type="button" data-action="fluxplus-close">×</button>
            </div>

            <div class="tg-modal-body">
                <div class="tg-fluxplus">
                    <div class="tg-fluxplus-hero" aria-hidden="true">
                        <div class="tg-fluxplus-star">
                            <svg width="108" height="108" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                <path d="M12 2L15.09 8.26L22 9.27L17 14.14L18.18 21.02L12 17.77L5.82 21.02L7 14.14L2 9.27L8.91 8.26L12 2Z" fill="#a855f7" stroke="#7c3aed" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>
                            </svg>
                        </div>
                    </div>

                    <div class="tg-fluxplus-title">FluxPlus+</div>
                    <div class="tg-fluxplus-subtitle">Выберите вариант подписки</div>

                    <div class="tg-fluxplus-plans">
                        ${plansHtml}
                    </div>
                </div>
            </div>
        `);
    }

    const giftStockCache = new Map();

    function getLocalGiftStockKey(gift) {
        if (!gift || !gift.id) return null;
        return `tg_gift_stock:${String(gift.id)}`;
    }

    function getLocalGiftStock(gift) {
        if (!gift || !gift.limited) return null;
        const key = getLocalGiftStockKey(gift);
        if (!key) return null;
        const stored = loadSetting(key, null);
        const limit = Math.max(0, Math.floor(Number(gift.limit) || 0));
        if (!stored || typeof stored !== 'object') {
            return { limit, remaining: limit };
        }
        const storedLimit = Math.max(0, Math.floor(Number(stored.limit) || 0));
        const baseLimit = storedLimit || limit;
        const remaining = Math.max(0, Math.floor(Number(stored.remaining) || 0));
        return { limit: baseLimit, remaining: Math.min(baseLimit, remaining) };
    }

    function setLocalGiftStock(gift, remaining) {
        if (!gift || !gift.limited) return;
        const key = getLocalGiftStockKey(gift);
        if (!key) return;
        const limit = Math.max(0, Math.floor(Number(gift.limit) || 0));
        const nextRemaining = Math.max(0, Math.floor(Number(remaining) || 0));
        saveSetting(key, { limit, remaining: Math.min(limit, nextRemaining) });
        giftStockCache.set(String(gift.id), Math.min(limit, nextRemaining));
    }

    function getGiftRemaining(gift) {
        if (!gift || !gift.limited) return null;
        const v = giftStockCache.get(String(gift.id));
        if (v === undefined || v === null) return null;
        return Math.max(0, Math.floor(Number(v) || 0));
    }

    async function fetchGiftStockRemote(gift) {
        if (!gift || !gift.limited) return null;
        if (!getApiBase()) {
            const local = getLocalGiftStock(gift);
            if (!local) return null;
            giftStockCache.set(String(gift.id), Math.max(0, Math.floor(Number(local.remaining) || 0)));
            return Math.max(0, Math.floor(Number(local.remaining) || 0));
        }
        const id = String(gift.id);
        const data = await apiFetch(`/api/gifts/stock/${encodeURIComponent(id)}?limit=${encodeURIComponent(String(Number(gift.limit) || 0))}`);
        const remaining = Math.max(0, Math.floor(Number(data?.remaining) || 0));
        giftStockCache.set(id, remaining);
        return remaining;
    }

    async function preloadLimitedGiftStocks() {
        const limited = starsGifts.filter(g => g && g.limited);
        await Promise.all(limited.map(g => fetchGiftStockRemote(g).catch(() => null)));
    }

    async function consumeGiftRemote(gift, quantity = 1) {
        const count = Math.max(1, Math.floor(Number(quantity) || 1));
        if (!gift || !gift.limited) return { remaining: null, soldOut: false };
        if (!getApiBase()) {
            const local = getLocalGiftStock(gift);
            const remaining = Math.max(0, Math.floor(Number(local?.remaining) || 0));
            if (remaining < count) {
                setLocalGiftStock(gift, remaining);
                return { remaining, soldOut: true };
            }
            const nextRemaining = remaining - count;
            setLocalGiftStock(gift, nextRemaining);
            return { remaining: nextRemaining, soldOut: false };
        }
        const id = String(gift.id);
        try {
            let remaining = null;
            for (let i = 0; i < count; i++) {
                const data = await apiFetch('/api/gifts/consume', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ giftId: id, limit: Number(gift.limit) || 0 })
                });
                remaining = Math.max(0, Math.floor(Number(data?.remaining) || 0));
            }
            giftStockCache.set(id, remaining);
            return { remaining, soldOut: false };
        } catch (e) {
            if (e && Number(e.status) === 409) {
                giftStockCache.set(id, 0);
                return { remaining: 0, soldOut: true };
            }
            throw e;
        }
    }

    async function sendGiftRemote(toUser, gift, message, hideName) {
        if (!toUser || !gift) throw new Error('missing_fields');
        const username = (toUser.username || '').toString().trim();
        if (!username) throw new Error('missing_username');
        await apiFetch('/api/gifts/send', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                toUsername: username,
                giftId: gift.id,
                emoji: gift.emoji,
                imageSrc: gift.imageSrc || null,
                price: gift.price,
                message: message || '',
                hideName: !!hideName,
            })
        });
    }

    async function syncMyGiftsFromServerBestEffort() {
        try {
            if (!getApiBase()) return;
            const token = getToken();
            if (!token) return;
            if (!currentUser || !currentUser.username) return;
            const data = await apiFetch(`/api/users/${encodeURIComponent(currentUser.username)}`);
            const key = `tg_gifts:${currentUser.id}`;

            const serverList = Array.isArray(data?.gifts) ? data.gifts : [];
            const existing = loadSetting(key, []);
            const localList = Array.isArray(existing) ? existing : [];

            if (!serverList.length && localList.length) {
                return;
            }

            const localById = new Map(localList.map(g => [String(g && g.id), g]));
            const merged = serverList.map((g) => {
                const prev = localById.get(String(g && g.id));
                return {
                    ...(g || {}),
                    imageSrc: (g && g.imageSrc) ? g.imageSrc : (prev ? (prev.imageSrc || null) : null),
                    isHidden: prev ? !!prev.isHidden : false,
                };
            });

            const mergedIds = new Set(merged.map(g => String(g && g.id)));
            for (const g of localList) {
                const id = String(g && g.id);
                if (!id || mergedIds.has(id)) continue;
                merged.push(g);
            }

            saveSetting(key, merged);
        } catch {
            return;
        }
    }

    const starsGifts = [
        { id: 'gift_heart', title: 'Сердце', price: 15 },
        { id: 'gift_bear', title: 'Мишка', price: 15 },
        { id: 'gift_box', title: 'Подарок', price: 25 },
        { id: 'gift_rose', title: 'Роза', price: 25 },
        { id: 'gift_cake', title: 'Торт', price: 50 },
        { id: 'gift_flowers', title: 'Букет', price: 50 },
        { id: 'gift_rocket', title: 'Ракета', price: 50 },
        { id: 'gift_trophy', title: 'Кубок', price: 100 },
        { id: 'gift_ring', title: 'Кольцо', price: 100 },
        { id: 'gift_limited_sunglasses', title: 'Очки', price: 30000, limited: true, limit: 100 },
        { id: 'gift_limited_redo', title: 'Redo', price: 25000, limited: true, limit: 2500 },
        { id: 'gift_limited_pepe', title: 'Pepe', price: 5000, limited: true, limit: 100 },
        {
            id: 'gift_artisan_brick',
            title: 'Artisan Brick',
            price: 5000,
            limited: true,
            limit: 7000,
            imageSrc: 'https://cdn.changes.tg/gifts/originals/6005797617768858105/Original.png'
        }
    ];

    const giftImageOverrides = {
        gift_limited_redo: 'assets/gifts/gift_limited_redo.png',
        gift_artisan_brick: 'https://cdn.changes.tg/gifts/originals/6005797617768858105/Original.png',
    };

    const artisanBrickModelNames = [
        'Art Nouveau',
        'Big Cubus',
        'Bomb Planted',
        'Brick 3310',
        'Buzzy Bee',
        'Cash Roll',
        'Cheesecake',
        'Cherry Ruby',
        'Chessboard',
        'Chocolate',
        'Concrete',
        'Delicate Wash',
        'Diamond',
        'Domino',
        'Duck Bath',
        'El Dorado',
        'Emerald',
        "Escher's Cube",
        'Fashion Bag',
        'Fifth Element',
        'Fight Club',
        'Firestarter',
        'Floppa Plush',
        'Foosball',
        'Game Console',
        'Gemstones',
        'Ghost Trap',
        'Gold Bar',
        'Gold Block',
        'Grand Piano',
        'Grass Block',
        'Harlequin',
        'Ice Mammoth',
        'Infinity Box',
        'Jewelry Box',
        'Keyboard',
        'Luggage',
        'Mimic Chest',
        'Molten Core',
        'Nuclear Waste',
        'Oranges',
        'Oriental',
        'Original',
        'Pearl',
        'Poker Chips',
        'Pro Gamer',
        'Pyramid',
        'Red Caviar',
        'Retro Player',
        'Safe Box',
        'Sandstone',
        'Sardines',
        'Scorpion',
        'Silver',
        'Switch',
        'TON Ledger',
        'Toxic Ooze',
        'Treasure',
        'USBrick',
        'VHS Tape',
        'Watermelon',
    ];

    const giftPatternDirectory = 'https://cdn.changes.tg/gifts/patterns/Algorithm%20Cup/png/';
    const defaultGiftPatternSrc = `${giftPatternDirectory}Academic%20Cap.png`;
    let giftPatternFilesPromise = null;
    const giftPatternAssignments = new Set();

    function getValidGiftPatternSrc(value) {
        if (!value) return '';
        try {
            const patternUrl = new URL(String(value));
            const directoryUrl = new URL(giftPatternDirectory);
            return patternUrl.origin === directoryUrl.origin
                && patternUrl.pathname.startsWith(directoryUrl.pathname)
                && patternUrl.pathname.toLowerCase().endsWith('.png')
                ? patternUrl.href
                : '';
        } catch {
            return '';
        }
    }

    function renderGiftPatternLayer(patternSrc) {
        const validPatternSrc = getValidGiftPatternSrc(patternSrc);
        if (!validPatternSrc) return '';
        return `<span class="tg-gift-pattern-layer" style="--tg-gift-pattern-image:url('${escapeHtml(validPatternSrc)}')" aria-hidden="true"></span>`;
    }

    async function getRandomGiftPatternSrc() {
        try {
            if (!giftPatternFilesPromise) {
                giftPatternFilesPromise = (async () => {
                    const response = await fetch(giftPatternDirectory);
                    if (!response.ok) throw new Error(`Pattern list request failed: ${response.status}`);
                    const html = await response.text();
                    const doc = new DOMParser().parseFromString(html, 'text/html');
                    const baseUrl = new URL(giftPatternDirectory);
                    return Array.from(doc.querySelectorAll('a[href]'))
                        .map(link => new URL(link.getAttribute('href'), baseUrl))
                        .filter(url => url.origin === baseUrl.origin
                            && url.pathname.startsWith(baseUrl.pathname)
                            && url.pathname.toLowerCase().endsWith('.png'))
                        .map(url => url.href);
                })();
            }

            const patterns = await giftPatternFilesPromise;
            if (!patterns.length) throw new Error('No gift patterns found');
            return patterns[Math.floor(Math.random() * patterns.length)];
        } catch (error) {
            console.error('Unable to load gift patterns:', error);
            return defaultGiftPatternSrc;
        }
    }

    function assignPatternsToExistingNfts(gifts) {
        const missingPatterns = (Array.isArray(gifts) ? gifts : []).filter(gift => {
            const upgrade = loadGiftUpgrade(gift);
            const id = gift && gift.id ? String(gift.id) : '';
            return id && upgrade && upgrade.locked && !upgrade.patternSrc && !giftPatternAssignments.has(id);
        });
        if (!missingPatterns.length) return;

        missingPatterns.forEach(gift => giftPatternAssignments.add(String(gift.id)));
        Promise.all(missingPatterns.map(async gift => {
            const patternSrc = await getRandomGiftPatternSrc();
            saveGiftUpgrade(gift, { patternSrc });
        })).then(() => {
            const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
            if (active && active.getAttribute('data-section') === 'my_profile') {
                renderSection('my_profile', { skipSync: true });
            }
        });
    }

    const giftUpgradeCatalog = {
        gift_limited_pepe: {
            title: 'Plush Pepe',
            collectible: 'Collectible',
            serialTotalText: '1K',
            models: [
                { id: 'default', title: 'Default', rarity: null, imageSrc: 'assets/gifts/gift_limited_pepe.png' },
                { id: 'pumpkin', title: 'Pumpkin', rarity: 3, imageSrc: 'assets/gifts/gift_limited_pepe_pumpkin.png' },
                { id: 'ghost', title: 'Ghost', rarity: 4, imageSrc: 'assets/gifts/gift_limited_pepe_ghost.png' },
                { id: 'ninja', title: 'Ninja', rarity: 2, imageSrc: 'assets/gifts/gift_limited_pepe_ninja.png' },
                { id: 'golden', title: 'Golden', rarity: 1, imageSrc: 'assets/gifts/gift_limited_pepe_golden.png' },
            ],
            backdrops: [
                { id: 'onyx_black', title: 'Onyx Black', rarity: 2, color: '#0d0f12' },
                { id: 'midnight_blue', title: 'Midnight Blue', rarity: 3, color: '#0b1b3a' },
                { id: 'emerald', title: 'Emerald', rarity: 3, color: '#064e3b' },
                { id: 'crimson', title: 'Crimson', rarity: 2, color: '#3f0a0a' },
                { id: 'sunset', title: 'Sunset', rarity: 1, color: '#3b1d0a' },
                {id: 'onyx_black', title: 'Black', rarity: 2, color: '#000000' },
                 
            ],
            symbols: [
                { id: 'illuminati', title: 'Illuminati', rarity: 0.5 },
                { id: 'star', title: 'Star', rarity: 1 },
                { id: 'fire', title: 'Fire', rarity: 1.5 },
                { id: 'sparkles', title: 'Sparkles', rarity: 2 },
            ]
        },
        gift_artisan_brick: {
            title: 'Artisan Brick',
            collectible: 'Collectible',
            serialTotalText: '7K',
            models: [
                {
                    id: 'original',
                    title: 'Original',
                    rarity: null,
                    imageSrc: 'https://cdn.changes.tg/gifts/originals/6005797617768858105/Original.png'
                },
                ...artisanBrickModelNames.filter(title => title !== 'Original').map((title) => {
                    const fileTitle = title === 'Grand Piano' ? 'Grand\u00a0Piano' : title;
                    return {
                        id: title.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, ''),
                        title,
                        rarity: null,
                        imageSrc: `https://cdn.changes.tg/gifts/models/Artisan%20Brick/png/${encodeURIComponent(fileTitle)}.png`
                    };
                })
            ],
            backdrops: [
                { id: 'onyx_black', title: 'Onyx Black', rarity: 2, color: '#0d0f12' },
                { id: 'midnight_blue', title: 'Midnight Blue', rarity: 3, color: '#0b1b3a' },
                { id: 'emerald', title: 'Emerald', rarity: 3, color: '#064e3b' },
                { id: 'crimson', title: 'Crimson', rarity: 2, color: '#3f0a0a' },
                { id: 'sunset', title: 'Sunset', rarity: 1, color: '#3b1d0a' },
                
            ],
            symbols: [
                { id: 'illuminati', title: 'Illuminati', rarity: 0.5 },
                { id: 'star', title: 'Star', rarity: 1 },
                { id: 'fire', title: 'Fire', rarity: 1.5 },
                { id: 'sparkles', title: 'Sparkles', rarity: 2 },
            ]
        }
    };

    function renderInlineIconSvg(name, size) {
        const s = Math.max(12, Math.min(28, Math.floor(Number(size) || 18)));
        const common = `width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true"`;
        const stroke = 'stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"';
        const n = String(name || '').toLowerCase();
        if (n === 'star') {
            return `<svg ${common}><path d="M12 17.27 18.18 21 16.54 13.97 22 9.24 14.81 8.63 12 2 9.19 8.63 2 9.24l5.46 4.73L5.82 21 12 17.27Z" ${stroke}/></svg>`;
        }
        if (n === 'symbol') {
            return `<svg ${common}><path d="M12 2l1.5 6L20 12l-6.5 4L12 22l-1.5-6L4 12l6.5-4L12 2Z" ${stroke}/></svg>`;
        }
        return `<svg ${common}><circle cx="12" cy="12" r="9" ${stroke}/></svg>`;
    }

    const STAR_HTML = renderInlineIconSvg('star', 14);

    function pickWeightedByRarity(items) {
        const list = Array.isArray(items) ? items.filter(Boolean) : [];
        if (!list.length) return null;

        const rares = [];
        const commons = [];

        for (const it of list) {
            const r = Number(it.rarity);
            if (Number.isFinite(r) && r > 0) rares.push({ it, w: r });
            else commons.push(it);
        }

        const sumRare = rares.reduce((acc, x) => acc + x.w, 0);
        const commonCount = commons.length;
        const commonPool = commonCount ? Math.max(1, 100 - sumRare) : 0;
        const commonW = commonCount ? (commonPool / commonCount) : 0;

        const weights = [];
        for (const x of rares) weights.push({ it: x.it, w: Math.max(0.0001, x.w) });
        for (const it of commons) weights.push({ it, w: Math.max(0.0001, commonW || 1) });

        const total = weights.reduce((acc, x) => acc + x.w, 0);
        let roll = Math.random() * total;
        for (const x of weights) {
            roll -= x.w;
            if (roll <= 0) return x.it;
        }
        return weights[weights.length - 1].it;
    }

    function isGiftUpgradable(gift) {
        const id = (gift && (gift.giftId || gift.id)) ? String(gift.giftId || gift.id) : '';
        return !!(id && giftUpgradeCatalog[id]);
    }

    function getGiftUpgradeKey(gift) {
        if (!gift || !gift.id) return null;
        return `tg_gift_upgrade:${String(gift.id)}`;
    }

    function getDefaultGiftUpgradeForGiftId(giftId) {
        const cfg = giftId ? giftUpgradeCatalog[String(giftId)] : null;
        if (!cfg) return null;
        const modelId = cfg.models && cfg.models[0] ? cfg.models[0].id : null;
        const backdropId = cfg.backdrops && cfg.backdrops[0] ? cfg.backdrops[0].id : null;
        const symbolId = cfg.symbols && cfg.symbols[0] ? cfg.symbols[0].id : null;
        return { modelId, backdropId, symbolId };
    }

    function loadGiftUpgrade(gift) {
        const key = getGiftUpgradeKey(gift);
        if (!key) return null;
        const raw = loadSetting(key, null);
        if (!raw || typeof raw !== 'object') return null;
        return {
            modelId: raw.modelId ? String(raw.modelId) : null,
            backdropId: raw.backdropId ? String(raw.backdropId) : null,
            symbolId: raw.symbolId ? String(raw.symbolId) : null,
            locked: !!raw.locked,
            serial: raw.serial ? Math.max(1, Math.floor(Number(raw.serial) || 0)) : null,
            patternSrc: getValidGiftPatternSrc(raw.patternSrc),
        };
    }

    function saveGiftUpgrade(gift, patch) {
        const key = getGiftUpgradeKey(gift);
        if (!key) return;
        const prev = loadGiftUpgrade(gift) || {};
        const next = { ...prev, ...(patch || {}) };
        saveSetting(key, next);
    }

    function getEffectiveGiftUpgrade(gift) {
        const giftId = (gift && (gift.giftId || gift.id)) ? String(gift.giftId || gift.id) : '';
        const base = getDefaultGiftUpgradeForGiftId(giftId) || { modelId: null, backdropId: null, symbolId: null };
        const saved = loadGiftUpgrade(gift) || {};
        return {
            modelId: saved.modelId || base.modelId,
            backdropId: saved.backdropId || base.backdropId,
            symbolId: saved.symbolId || base.symbolId,
            locked: !!saved.locked,
            serial: saved.serial ? Math.max(1, Math.floor(Number(saved.serial) || 0)) : null,
            patternSrc: getValidGiftPatternSrc(saved.patternSrc) || (saved.locked ? defaultGiftPatternSrc : ''),
        };
    }

    function isGiftUpgradeLocked(gift) {
        return !!(getEffectiveGiftUpgrade(gift)?.locked);
    }

    function getNextGiftSerialKey(giftId) {
        if (!giftId) return null;
        return `tg_gift_serial_next:${String(giftId)}`;
    }

    function allocateGiftSerial(giftId) {
        const key = getNextGiftSerialKey(giftId);
        if (!key) return null;
        const current = Math.max(1, Math.floor(Number(loadSetting(key, 1)) || 1));
        saveSetting(key, current + 1);
        return current;
    }

    function resolveGiftImageSrc(gift) {
        const id = (gift && (gift.giftId || gift.id)) ? String(gift.giftId || gift.id) : '';
        if (!id) return gift && gift.imageSrc ? String(gift.imageSrc) : '';

        if (gift && gift.giftId && gift.id && giftUpgradeCatalog[id]) {
            const cfg = giftUpgradeCatalog[id];
            const up = getEffectiveGiftUpgrade(gift);
            if (up && up.locked) {
                const model = (cfg.models || []).find(m => String(m.id) === String(up.modelId));
                if (model && model.imageSrc) return String(model.imageSrc);
            }
        }

        if (gift && gift.imageSrc) return String(gift.imageSrc);
        if (giftImageOverrides[id]) return String(giftImageOverrides[id]);
        return `assets/gifts/${id}.png`;
    }

    function renderGiftMedia(gift, className) {
        const cls = (className || '').toString().trim();
        const src = resolveGiftImageSrc(gift);
        if (src) {
            const safeCls = escapeHtml(cls);
            const safeSrc = escapeHtml(src);
            return `<img class="${safeCls}" src="${safeSrc}" alt="gift" onerror="this.remove()">`;
        }
        return '';
    }

    function fmtRarity(v) {
        const num = Number(v);
        if (!Number.isFinite(num) || num <= 0) return '';
        return `${num}%`;
    }

    function renderGiftPinMenu(gift) {
        const isPinned = isGiftPinned(currentUser, gift);
        const isProfilePinned = isProfileNft(currentUser, gift);
        const avatarAction = !gift.isHidden || isPinned
            ? `<button class="tg-gift-pin-menu-item" type="button" role="menuitem" data-action="gift-toggle-pin" data-gift-id="${escapeHtml(String(gift.id))}">${isPinned ? 'Открепить от аватара' : 'Закрепить у аватара'}</button>`
            : '';
        const profileAction = isGiftUpgradable(gift) && (!gift.isHidden || isProfilePinned)
            ? `<button class="tg-gift-pin-menu-item" type="button" role="menuitem" data-action="gift-toggle-profile-nft" data-gift-id="${escapeHtml(String(gift.id))}">${isProfilePinned ? 'Открепить NFT от профиля' : 'Закрепить NFT после ника'}</button>`
            : '';
        if (!avatarAction && !profileAction) return '';

        return `
            <div class="tg-gift-pin-menu">
                <button class="tg-gift-pin-menu-trigger" type="button" data-action="gift-pin-menu-toggle" aria-label="Действия с подарком" aria-expanded="false">
                    <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                        <circle cx="12" cy="5" r="1.8"></circle>
                        <circle cx="12" cy="12" r="1.8"></circle>
                        <circle cx="12" cy="19" r="1.8"></circle>
                    </svg>
                </button>
                <div class="tg-gift-pin-menu-items" role="menu" hidden>
                    ${avatarAction}
                    ${profileAction}
                </div>
            </div>
        `;
    }

    function renderGiftUpgradeModal(gift) {
        if (!gift) return;
        const giftId = (gift && (gift.giftId || gift.id)) ? String(gift.giftId || gift.id) : '';
        const cfg = giftId ? giftUpgradeCatalog[giftId] : null;
        if (!cfg) return;

        const up = getEffectiveGiftUpgrade(gift);
        const locked = !!up.locked;
        const model = (cfg.models || []).find(m => String(m.id) === String(up.modelId)) || (cfg.models || [])[0];
        const backdrop = (cfg.backdrops || []).find(b => String(b.id) === String(up.backdropId)) || (cfg.backdrops || [])[0];
        const symbol = (cfg.symbols || []).find(s => String(s.id) === String(up.symbolId)) || (cfg.symbols || [])[0];

        const ownerName = (currentUser && currentUser.username) ? `@${String(currentUser.username)}` : (currentUser ? getUserDisplayName(currentUser) : 'Вы');
        const ownerAvatar = currentUser && currentUser.avatarDataUrl
            ? `<img class="tg-gift-upgrade-owner-avatar-img" src="${escapeHtml(currentUser.avatarDataUrl)}" alt="avatar">`
            : `<span class="tg-gift-upgrade-owner-avatar-letter">${escapeHtml(ownerName.charAt(0) || '?')}</span>`;

        const backdropColor = backdrop && backdrop.color ? String(backdrop.color) : '#0d0f12';
        const modelImg = model && model.imageSrc ? String(model.imageSrc) : resolveGiftImageSrc(gift);
        const patternLayer = locked ? renderGiftPatternLayer(up.patternSrc || defaultGiftPatternSrc) : '';
        const renderOptionButtons = (type, items, activeId) => {
            const list = Array.isArray(items) ? items : [];
            return list.map(it => {
                const isActive = String(it.id) === String(activeId);
                return `<button class="tg-gift-upgrade-pill ${isActive ? 'is-active' : ''} ${locked ? 'is-disabled' : ''}" type="button" ${locked ? 'disabled' : ''} data-action="gift-upgrade-set" data-gift-id="${escapeHtml(String(gift.id))}" data-upgrade-type="${escapeHtml(String(type))}" data-upgrade-id="${escapeHtml(String(it.id))}">${escapeHtml(String(it.title || it.id))}</button>`;
            }).join('');
        };

        const serialText = up.serial ? `${String(up.serial)}/${String(cfg.serialTotalText || '')}` : '';
        const collectibleText = up.serial ? `${String(cfg.collectible || 'Collectible')} #${String(up.serial)}` : `${String(cfg.collectible || 'Collectible')} #—`;

        openModal(`
            <div class="tg-modal-header">
                <button class="tg-modal-back" type="button" data-action="gift-upgrade-back" data-gift-id="${escapeHtml(String(gift.id))}">‹</button>
                <div class="tg-modal-title"></div>
                <button class="tg-modal-close" type="button" data-action="gift-close">×</button>
            </div>

            <div class="tg-gift-upgrade">
                <div class="tg-gift-upgrade-hero ${patternLayer ? 'has-pattern' : ''}" style="background-color:${escapeHtml(backdropColor)}">
                    ${patternLayer}
                    <div class="tg-gift-upgrade-image-wrap">
                        <img class="tg-gift-upgrade-image" src="${escapeHtml(modelImg)}" alt="gift" onerror="this.style.display='none'">
                    </div>
                </div>

                <div class="tg-gift-upgrade-title">${escapeHtml(String(cfg.title || 'Gift'))}</div>
                <div class="tg-gift-upgrade-subtitle">${escapeHtml(collectibleText)}</div>

                <div class="tg-gift-upgrade-table">
                    <div class="tg-gift-upgrade-row">
                        <div class="tg-gift-upgrade-label">Owner</div>
                        <div class="tg-gift-upgrade-value">
                            <span class="tg-gift-upgrade-owner-left">
                                ${serialText ? `<span class="tg-gift-upgrade-owner-serial">${escapeHtml(String(up.serial || ''))}</span>` : ''}
                                <span class="tg-gift-upgrade-owner-avatar">${ownerAvatar}</span>
                                <span class="tg-gift-upgrade-owner-name">${escapeHtml(ownerName)}</span>
                            </span>
                            ${serialText ? `<span class="tg-gift-upgrade-owner-right">${escapeHtml(serialText)}</span>` : ''}
                        </div>
                    </div>
                    <div class="tg-gift-upgrade-row">
                        <div class="tg-gift-upgrade-label">Model</div>
                        <div class="tg-gift-upgrade-value">
                            <span>${escapeHtml(String(model && model.title ? model.title : ''))}</span>
                            <span class="tg-gift-upgrade-meta">${escapeHtml(fmtRarity(model && model.rarity))}</span>
                        </div>
                    </div>
                    <div class="tg-gift-upgrade-row">
                        <div class="tg-gift-upgrade-label">Backdrop</div>
                        <div class="tg-gift-upgrade-value">
                            <span>${escapeHtml(String(backdrop && backdrop.title ? backdrop.title : ''))}</span>
                            <span class="tg-gift-upgrade-meta">${escapeHtml(fmtRarity(backdrop && backdrop.rarity))}</span>
                        </div>
                    </div>
                    <div class="tg-gift-upgrade-row">
                        <div class="tg-gift-upgrade-label">Symbol</div>
                        <div class="tg-gift-upgrade-value">
                            <span>${escapeHtml(String(symbol && symbol.title ? symbol.title : ''))}</span>
                            <span class="tg-gift-upgrade-meta">${escapeHtml(fmtRarity(symbol && symbol.rarity))}</span>
                        </div>
                    </div>
                </div>

                ${renderGiftPinMenu(gift)}
                <div class="tg-gift-upgrade-footer">
                    ${locked ? '' : `<button class="tg-gift-upgrade-commit" type="button" data-action="gift-upgrade-commit" data-gift-id="${escapeHtml(String(gift.id))}">Улучшить</button>`}
                    <button class="tg-gift-upgrade-done" type="button" data-action="gift-close">Готово</button>
                </div>
            </div>
        `);
    }

    let giftFlow = {
        recipient: null,
        gift: null,
        quantity: 1
    };

    let giftRecipientCandidates = [];

    async function getAllUsers(query) {
        try {
            const q = (query || '').toString().trim();
            const data = await apiFetch(`/api/users/search?q=${encodeURIComponent(q)}`);
            const list = Array.isArray(data.users) ? data.users : [];
            return list;
        } catch {
            return [];
        }
    }

    function getLocalUsers() {
        try {
            const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
            return Array.isArray(users) ? users : [];
        } catch {
            return [];
        }
    }

    function getUserDisplayName(user) {
        const name = (user && user.name) ? user.name : 'Пользователь';
        const username = (user && user.username) ? `@${user.username}` : '';
        return username ? `${name} ${username}` : name;
    }

    function openModal(html) {
        closeModal();
        const overlay = document.createElement('div');
        overlay.className = 'tg-modal-overlay';
        overlay.addEventListener('click', (e) => {
            if (e.target === overlay) closeModal();
        });
        overlay.innerHTML = `
            <div class="tg-modal" role="dialog" aria-modal="true">
                ${html}
            </div>
        `;
        document.body.appendChild(overlay);
    }

    function closeModal() {
        const existing = document.querySelector('.tg-modal-overlay');
        if (existing) existing.remove();
    }

    let giftSearchSeq = 0;
    let giftSearchTimer = null;

    async function updateRecipientListInModal(query) {
        const overlay = document.querySelector('.tg-modal-overlay');
        if (!overlay) return;
        const listRoot = overlay.querySelector('.tg-recipient-list');
        if (!listRoot) return;

        const q = (query || '').toString().trim().toLowerCase();
        const seq = ++giftSearchSeq;

        const users = await getAllUsers(q);
        if (seq !== giftSearchSeq) return;

        const candidates = [];
        if (currentUser) candidates.push(currentUser);
        for (const u of (Array.isArray(users) ? users : [])) {
            if (!currentUser || String(u.id) !== String(currentUser.id)) {
                candidates.push(u);
            }
        }

        giftRecipientCandidates = candidates;

        const listHtml = candidates.map(u => {
            const isMe = u.id === currentUser.id;
            const title = escapeHtml(getUserDisplayName(u));
            const subtitle = isMe ? 'подарок себе' : '';
            const avatarLetter = escapeHtml(((u.name || '?').charAt(0) || '?').toUpperCase());
            const avatar = u.avatarDataUrl
                ? `<img class="tg-recipient-avatar-img" src="${u.avatarDataUrl}" alt="avatar">`
                : `<span class="tg-recipient-avatar-letter">${avatarLetter}</span>`;
            return `
                <button class="tg-recipient-item" type="button" data-action="gift-select-recipient" data-user-id="${escapeHtml(String(u.id))}">
                    <div class="tg-recipient-avatar">${avatar}</div>
                    <div class="tg-recipient-meta">
                        <div class="tg-recipient-name">${title}</div>
                        ${subtitle ? `<div class="tg-recipient-sub">${escapeHtml(subtitle)}</div>` : ''}
                    </div>
                </button>
            `;
        }).join('');

        listRoot.innerHTML = listHtml || `<div class="tg-modal-empty">Ничего не найдено</div>`;
    }

    async function renderRecipientModal(query) {
        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Отправить подарок</div>
                <button class="tg-modal-close" type="button" data-action="gift-close">×</button>
            </div>
            <div class="tg-modal-body">
                <input class="tg-modal-search" type="text" placeholder="Поиск" value="${escapeHtml(query || '')}" data-action="gift-search">
                <div class="tg-recipient-list">
                    <div class="tg-modal-empty">Введите запрос</div>
                </div>
            </div>
            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="gift-close">Отмена</button>
            </div>
        `);

        updateRecipientListInModal(query);
    }

    async function renderGiftGridModal() {
        const name = giftFlow.recipient ? getUserDisplayName(giftFlow.recipient) : '';
        await preloadLimitedGiftStocks();
        const grid = starsGifts.map(g => {
            const isLimited = !!g.limited;
            const remaining = getGiftRemaining(g);
            const soldOut = isLimited && remaining !== null && remaining <= 0;
            const ribbon = isLimited
                ? `<span class="tg-gift-ribbon ${soldOut ? 'is-soldout' : 'is-limited'}">${soldOut ? 'sold out' : 'limited'}</span>`
                : '';

            const remainingText = !isLimited
                ? ''
                : (remaining === null
                    ? `<div class="tg-gift-remaining">Осталось: …/${escapeHtml(String(Number(g.limit) || 0))}</div>`
                    : (soldOut
                        ? `<div class="tg-gift-remaining is-soldout">Продано</div>`
                        : `<div class="tg-gift-remaining">Осталось: ${escapeHtml(String(remaining))}/${escapeHtml(String(Number(g.limit) || 0))}</div>`));

            return `
                <button class="tg-gift-card ${soldOut ? 'is-soldout' : ''}" type="button" data-action="gift-select-gift" data-gift-id="${escapeHtml(g.id)}" ${soldOut ? 'disabled' : ''}>
                    ${ribbon}
                    <div class="tg-gift-emoji">${renderGiftMedia(g, 'tg-gift-emoji-media')}</div>
                    <div class="tg-gift-price"><span class="tg-currency-ic" aria-hidden="true">${STAR_HTML}</span> ${escapeHtml(String(g.price))}</div>
                    ${remainingText}
                </button>
            `;
        }).join('');

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Отправить подарок</div>
                <button class="tg-modal-close" type="button" data-action="gift-close">×</button>
            </div>
            <div class="tg-modal-subtitle">Кому: ${escapeHtml(name)}</div>
            <div class="tg-modal-body">
                <div class="tg-gift-grid">${grid}</div>
            </div>
            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="gift-back">Назад</button>
            </div>
        `);
    }

    function renderGiftConfirmModal() {
        const fromName = getUserDisplayName(currentUser);
        const toName = giftFlow.recipient ? getUserDisplayName(giftFlow.recipient) : '';
        const gift = giftFlow.gift;
        if (!gift) return;

        const isSelfGift = giftFlow.recipient && currentUser && String(giftFlow.recipient.id) === String(currentUser.id);
        const quantity = Math.max(1, Math.floor(Number(giftFlow.quantity) || 1));
        const totalPrice = (Number(gift.price) || 0) * quantity;

        const hideName = !!loadSetting('tg_settings.gifts.hideName', false);
        const msg = loadSetting('tg_settings.gifts.message', '');

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Отправить подарок</div>
                <button class="tg-modal-close" type="button" data-action="gift-close">×</button>
            </div>
            <div class="tg-confirm-card">
                <div class="tg-confirm-gift">${renderGiftMedia(gift, 'tg-confirm-gift-media')}</div>
                <div class="tg-confirm-title">${isSelfGift ? 'Подарок себе' : `Подарок от ${escapeHtml(fromName)}`}</div>
                <div class="tg-confirm-sub">Кому: ${isSelfGift ? 'себе' : escapeHtml(toName)}</div>
            </div>

            <div class="tg-modal-body">
                <div class="tg-confirm-quantity">
                    <span class="tg-confirm-label">Количество</span>
                    <div class="tg-confirm-quantity-control">
                        <button type="button" data-action="gift-quantity" data-delta="-1" aria-label="Меньше">−</button>
                        <input type="number" min="1" step="1" value="${quantity}" data-action="gift-quantity-input" aria-label="Количество подарков">
                        <button type="button" data-action="gift-quantity" data-delta="1" aria-label="Больше">+</button>
                    </div>
                </div>

                <label class="tg-confirm-field">
                    <div class="tg-confirm-label">Ваше сообщение</div>
                    <input class="tg-input" type="text" value="${escapeHtml(msg)}" data-setting="tg_settings.gifts.message">
                </label>

                <label class="tg-confirm-checkbox">
                    <input type="checkbox" ${hideName ? 'checked' : ''} data-setting="tg_settings.gifts.hideName">
                    <span>Скрыть моё имя</span>
                </label>
                <div class="tg-confirm-hint">Вы можете скрыть своё имя и сообщение от всех, кто просматривает ваш профиль.</div>
            </div>

            <div class="tg-modal-footer tg-modal-footer-sticky">
                <button class="tg-pay-btn" type="button" data-action="gift-pay">Отправить ${quantity} шт. за <span class="tg-currency-ic" aria-hidden="true">${STAR_HTML}</span> ${escapeHtml(String(totalPrice))}</button>
            </div>
        `);
    }

    function saveGiftTransaction(fromUser, toUser, gift, message, hideName) {
        const key = `tg_gifts:${toUser.id}`;
        const existing = loadSetting(key, []);
        const list = Array.isArray(existing) ? existing : [];
        list.unshift({
            id: `${Date.now()}_${Math.random().toString(16).slice(2)}`,
            fromUserId: hideName ? null : fromUser.id,
            toUserId: toUser.id,
            giftId: gift.id,
            emoji: gift.emoji,
            imageSrc: gift.imageSrc || null,
            price: gift.price,
            message: message || '',
            hideName: !!hideName,
            isHidden: false,
            ts: Date.now()
        });
        saveSetting(key, list);
    }

    function getGiftsForUser(user) {
        if (!user || !user.id) return [];
        const key = `tg_gifts:${user.id}`;
        const existing = loadSetting(key, []);
        return Array.isArray(existing) ? existing : [];
    }

    function getProfileNftId(user) {
        if (!user || !user.id) return '';
        const selected = loadSetting(`tg_profile_nft:${user.id}`, null);
        if (selected && typeof selected === 'object' && selected.id) return String(selected.id);
        return selected ? String(selected) : '';
    }

    function getProfileNft(user) {
        const id = getProfileNftId(user);
        if (!id) return null;
        const gift = getGiftsForUser(user).find(item => String(item.id) === id);
        if (!gift || gift.isHidden || !isGiftUpgradable(gift)) return null;
        return {
            gift,
            imageSrc: resolveGiftImageSrc(gift),
            backdropColor: getGiftBackdropColor(gift),
        };
    }

    function isProfileNft(user, gift) {
        return !!(gift && gift.id && getProfileNftId(user) === String(gift.id));
    }

    function saveProfileNft(user, gift) {
        if (!user || !user.id) return false;
        const key = `tg_profile_nft:${user.id}`;
        if (!gift) {
            saveSetting(key, null);
            return true;
        }

        const pinnedEntries = getPinnedGiftEntries(user);
        const alreadyPinned = pinnedEntries.some(entry => String(entry.id) === String(gift.id));
        if (!alreadyPinned && pinnedEntries.length + 1 > MAX_PINNED_GIFTS) return false;

        const pinnedKey = `tg_pinned_gifts:${user.id}`;
        const pinned = pinnedEntries.filter(entry => String(entry.id) !== String(gift.id));
        saveSetting(pinnedKey, pinned);
        saveSetting(key, {
            id: String(gift.id),
            imageSrc: resolveGiftImageSrc(gift),
            backdropColor: getGiftBackdropColor(gift),
        });
        return true;
    }

    function refreshProfileNft(user, gift) {
        if (!isProfileNft(user, gift)) return;
        saveSetting(`tg_profile_nft:${user.id}`, {
            id: String(gift.id),
            imageSrc: resolveGiftImageSrc(gift),
            backdropColor: getGiftBackdropColor(gift),
        });
    }

    function renderProfileNftBadgeHtml(user) {
        const profileNft = getProfileNft(user);
        if (!profileNft || !profileNft.imageSrc) return '';
        return `<button class="tg-profile-nft-badge" type="button" data-action="profile-nft-open" data-gift-id="${escapeHtml(String(profileNft.gift.id))}" aria-label="Открыть NFT профиля" title="Открыть NFT профиля"><img src="${escapeHtml(profileNft.imageSrc)}" alt=""></button>`;
    }

    function getPinnedGiftEntries(user) {
        if (!user || !user.id) return [];
        const key = `tg_pinned_gifts:${user.id}`;
        const entries = loadSetting(key, []);
        if (!Array.isArray(entries)) return [];
        const profileNftId = getProfileNftId(user);
        const maxAvatarPins = Math.max(0, MAX_PINNED_GIFTS - (profileNftId ? 1 : 0));
        const validEntries = entries
            .filter(entry => entry && entry.id && String(entry.id) !== profileNftId)
            .slice(0, maxAvatarPins);
        if (validEntries.length !== entries.length) saveSetting(key, validEntries);
        return validEntries;
    }

    function isGiftPinned(user, gift) {
        if (!gift || !gift.id) return false;
        return getPinnedGiftEntries(user).some(entry => String(entry.id) === String(gift.id));
    }

    function togglePinnedGift(user, gift) {
        if (!user || !gift || !gift.id) return false;
        const entries = getPinnedGiftEntries(user);
        const index = entries.findIndex(entry => String(entry.id) === String(gift.id));
        if (index >= 0) {
            entries.splice(index, 1);
        } else {
            const profileNftId = getProfileNftId(user);
            const isMovingProfileNft = profileNftId === String(gift.id);
            if (!isMovingProfileNft && entries.length + (profileNftId ? 1 : 0) >= MAX_PINNED_GIFTS) return false;
            if (isMovingProfileNft) saveProfileNft(user, null);
            entries.push({
                id: String(gift.id),
                imageSrc: resolveGiftImageSrc(gift),
                backdropColor: getGiftBackdropColor(gift),
            });
        }
        saveSetting(`tg_pinned_gifts:${user.id}`, entries);
        return true;
    }

    function refreshPinnedGiftImage(user, gift) {
        if (!isGiftPinned(user, gift)) return;
        const entries = getPinnedGiftEntries(user);
        const entry = entries.find(item => String(item.id) === String(gift.id));
        if (!entry) return;
        entry.imageSrc = resolveGiftImageSrc(gift);
        entry.backdropColor = getGiftBackdropColor(gift);
        saveSetting(`tg_pinned_gifts:${user.id}`, entries);
    }

    function getGiftBackdropColor(gift) {
        if (!gift) return '';
        const giftId = String(gift.giftId || gift.id || '');
        const cfg = giftUpgradeCatalog[giftId];
        if (!cfg) return '';
        const up = getEffectiveGiftUpgrade(gift);
        const backdrop = (cfg.backdrops || []).find(item => String(item.id) === String(up.backdropId))
            || (cfg.backdrops || [])[0];
        return backdrop && backdrop.color ? String(backdrop.color) : '';
    }

    function renderPinnedGiftOrbitHtml(user) {
        const gifts = getGiftsForUser(user);
        const pinnedGifts = getPinnedGiftEntries(user)
            .map(entry => gifts.find(gift => String(gift.id) === String(entry.id)))
            .filter(gift => gift && !gift.isHidden)
            .map(gift => ({
                gift,
                imageSrc: resolveGiftImageSrc(gift),
                backdropColor: getGiftBackdropColor(gift),
            }))
            .filter(item => item.imageSrc);
        if (!pinnedGifts.length) return '';

        const positions = [
            [-115, -105], [-45, -112], [30, -112], [105, -105],
            [-145, -25], [145, -25], [-130, 55], [130, 55],
            [-68, -65], [68, -65],
        ];
        const orbits = pinnedGifts.map(({ gift, imageSrc, backdropColor }, index) => {
            const position = positions[index % positions.length];
            const layer = Math.floor(index / positions.length);
            const scale = 0.75;
            const x = Math.round((position[0] + layer * 14) * scale);
            const y = Math.round((position[1] + layer * 14) * scale);
            const delay = -(index * 0.35).toFixed(2);
            const backdropStyle = backdropColor
                ? ` style="--tg-pinned-x:${x}px;--tg-pinned-y:${y}px;animation-delay:${delay}s;--tg-pinned-gift-bg:${escapeHtml(backdropColor)}"`
                : ` style="--tg-pinned-x:${x}px;--tg-pinned-y:${y}px;animation-delay:${delay}s"`;
            return `<button class="tg-pinned-gift-orbit" type="button" data-action="pinned-gift-open" data-gift-id="${escapeHtml(String(gift.id))}"${backdropStyle}><img src="${escapeHtml(imageSrc)}" alt=""></button>`;
        }).join('');
        return `<span class="tg-pinned-gift-orbits">${orbits}</span>`;
    }

    function ensureAvatarStackWrapper(el) {
        if (!el) return null;
        const parent = el.parentElement;
        if (parent && parent.classList && parent.classList.contains('tg-avatar-stack')) {
            return parent;
        }
        if (!parent) return null;
        const wrap = document.createElement('span');
        wrap.className = 'tg-avatar-stack';
        parent.insertBefore(wrap, el);
        wrap.appendChild(el);
        return wrap;
    }

    function getAvatarStackPresetClass(el) {
        if (!el) return '';
        if (el.id === 'settings-avatar') return 'tg-avatar-stack--header';
        if (el.classList && el.classList.contains('tg-profile-preview-avatar')) return 'tg-avatar-stack--profile-preview';
        return '';
    }

    function updatePinnedGiftsAroundAvatar(avatarElement, user) {
        const stack = ensureAvatarStackWrapper(avatarElement);
        if (!stack) return;
        const preset = getAvatarStackPresetClass(avatarElement);
        if (preset) stack.classList.add(preset);

        const previous = stack.querySelector('.tg-pinned-gift-orbits');
        if (previous) previous.remove();
        const orbitHtml = renderPinnedGiftOrbitHtml(user);
        stack.classList.toggle('tg-avatar-stack--pinned', !!orbitHtml);
        if (orbitHtml) stack.insertAdjacentHTML('beforeend', orbitHtml);
    }

    function updateGiftForUser(user, giftId, patch) {
        if (!user || !user.id || !giftId) return;
        const key = `tg_gifts:${user.id}`;
        const existing = loadSetting(key, []);
        const list = Array.isArray(existing) ? existing : [];
        const idx = list.findIndex(g => String(g.id) === String(giftId));
        if (idx === -1) return;
        list[idx] = { ...list[idx], ...(patch || {}) };
        saveSetting(key, list);
    }

    function getGiftSenderMeta(gift) {
        if (!gift) return { name: 'Анонимно', avatarDataUrl: null, letter: '?' };
        if (!gift.fromUserId) return { name: 'Анонимно', avatarDataUrl: null, letter: '?' };
        const users = getLocalUsers();
        const u = users.find(us => String(us.id) === String(gift.fromUserId));
        const name = u ? getUserDisplayName(u) : 'Пользователь';
        const avatarDataUrl = u && u.avatarDataUrl ? u.avatarDataUrl : null;
        const letter = u && u.name ? (u.name.charAt(0) || '?').toUpperCase() : '?';
        return { name, avatarDataUrl, letter };
    }

    function renderGiftViewModal(gift) {
        if (!gift) return;
        const sender = getGiftSenderMeta(gift);
        const date = gift.ts ? new Date(gift.ts) : null;
        const when = date ? date.toLocaleString() : '-';
        const price = Number(gift.price) || 0;

        const isHidden = !!gift.isHidden;
        const visibilityText = isHidden ? 'Подарок скрыт в Вашем профиле.' : 'Подарок виден в Вашем профиле.';
        const toggleText = isHidden ? 'Показать' : 'Скрыть';

        const okText = 'OK';
        const isUpgradable = isGiftUpgradable(gift);
        const isLocked = isGiftUpgradeLocked(gift);
        const upgradeBtnText = isLocked ? 'Улучшение' : 'Улучшить';
        const upgrade = isLocked ? getEffectiveGiftUpgrade(gift) : null;
        const backdrop = upgrade && giftUpgradeCatalog[String(gift.giftId || gift.id)]
            ? giftUpgradeCatalog[String(gift.giftId || gift.id)].backdrops.find(item => String(item.id) === String(upgrade.backdropId))
            : null;
        const patternLayer = upgrade ? renderGiftPatternLayer(upgrade.patternSrc || defaultGiftPatternSrc) : '';

        const senderAvatar = sender.avatarDataUrl
            ? `<img class="tg-gift-view-from-avatar-img" src="${sender.avatarDataUrl}" alt="avatar">`
            : `<span class="tg-gift-view-from-avatar-letter">${escapeHtml(sender.letter)}</span>`;

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title"></div>
                <button class="tg-modal-close" type="button" data-action="gift-close">×</button>
            </div>

            <div class="tg-gift-view">
                <div class="tg-gift-view-emoji ${patternLayer ? 'has-pattern' : ''}"${backdrop && backdrop.color ? ` style="background-color:${escapeHtml(backdrop.color)}"` : ''}>${patternLayer}${renderGiftMedia(gift, 'tg-gift-view-emoji-media')}</div>
                <div class="tg-gift-view-title">Подарок Вам</div>
                <div class="tg-gift-view-subtitle">Вы можете хранить этот подарок стоимостью ${escapeHtml(String(price))} звёзд в своём профиле.</div>

                <div class="tg-gift-view-table">
                    <div class="tg-gift-view-row">
                        <div class="tg-gift-view-label">От</div>
                        <div class="tg-gift-view-value">
                            <span class="tg-gift-view-from-avatar">${senderAvatar}</span>
                            <span class="tg-gift-view-from-name">${escapeHtml(sender.name)}</span>
                        </div>
                    </div>
                    <div class="tg-gift-view-row">
                        <div class="tg-gift-view-label">Дата</div>
                        <div class="tg-gift-view-value">${escapeHtml(when)}</div>
                    </div>
                    <div class="tg-gift-view-row">
                        <div class="tg-gift-view-label">Стоимость</div>
                        <div class="tg-gift-view-value"><span class="tg-currency-ic" aria-hidden="true">${STAR_HTML}</span> ${escapeHtml(String(price))}</div>
                    </div>
                </div>

                <div class="tg-gift-view-visibility">
                    <span>${escapeHtml(visibilityText)}</span>
                    <button class="tg-gift-view-link" type="button" data-action="gift-toggle-visibility" data-gift-id="${escapeHtml(String(gift.id))}">${escapeHtml(toggleText)}</button>
                </div>

                ${renderGiftPinMenu(gift)}
                <div class="tg-gift-view-footer">
                    ${isUpgradable ? `<button class="tg-gift-view-upgrade" type="button" data-action="gift-upgrade-open" data-gift-id="${escapeHtml(String(gift.id))}">${escapeHtml(upgradeBtnText)}</button>` : ''}
                    <button class="tg-gift-view-ok" type="button" data-action="gift-view-ok">${escapeHtml(okText)}</button>
                </div>
            </div>
        `);
    }

    const languages = [
        { code: 'ru', native: 'Русский', english: 'Russian' },
        { code: 'en', native: 'English', english: 'English' },
        { code: 'uk', native: 'Українська', english: 'Ukrainian' },
        { code: 'be', native: 'Беларуская', english: 'Belarusian' },
        { code: 'pl', native: 'Polski', english: 'Polish' },
        { code: 'de', native: 'Deutsch', english: 'German' },
        { code: 'fr', native: 'Français', english: 'French' },
        { code: 'es', native: 'Español', english: 'Spanish' },
        { code: 'pt', native: 'Português', english: 'Portuguese' },
        { code: 'pt-BR', native: 'Português (Brasil)', english: 'Portuguese (Brazil)' },
        { code: 'it', native: 'Italiano', english: 'Italian' },
        { code: 'nl', native: 'Nederlands', english: 'Dutch' },
        { code: 'sv', native: 'Svenska', english: 'Swedish' },
        { code: 'no', native: 'Norsk', english: 'Norwegian' },
        { code: 'da', native: 'Dansk', english: 'Danish' },
        { code: 'fi', native: 'Suomi', english: 'Finnish' },
        { code: 'cs', native: 'Čeština', english: 'Czech' },
        { code: 'sk', native: 'Slovenčina', english: 'Slovak' },
        { code: 'hu', native: 'Magyar', english: 'Hungarian' },
        { code: 'ro', native: 'Română', english: 'Romanian' },
        { code: 'bg', native: 'Български', english: 'Bulgarian' },
        { code: 'sr', native: 'Српски', english: 'Serbian' },
        { code: 'hr', native: 'Hrvatski', english: 'Croatian' },
        { code: 'sl', native: 'Slovenščina', english: 'Slovenian' },
        { code: 'et', native: 'Eesti', english: 'Estonian' },
        { code: 'lv', native: 'Latviešu', english: 'Latvian' },
        { code: 'lt', native: 'Lietuvių', english: 'Lithuanian' },
        { code: 'el', native: 'Ελληνικά', english: 'Greek' },
        { code: 'tr', native: 'Türkçe', english: 'Turkish' },
        { code: 'az', native: 'Azərbaycanca', english: 'Azerbaijani' },
        { code: 'ka', native: 'ქართული', english: 'Georgian' },
        { code: 'hy', native: 'Հայերեն', english: 'Armenian' },
        { code: 'he', native: 'עברית', english: 'Hebrew' },
        { code: 'ar', native: 'العربية', english: 'Arabic' },
        { code: 'fa', native: 'فارسی', english: 'Persian' },
        { code: 'ur', native: 'اردو', english: 'Urdu' },
        { code: 'hi', native: 'हिन्दी', english: 'Hindi' },
        { code: 'bn', native: 'বাংলা', english: 'Bengali' },
        { code: 'ta', native: 'தமிழ்', english: 'Tamil' },
        { code: 'te', native: 'తెలుగు', english: 'Telugu' },
        { code: 'mr', native: 'मराठी', english: 'Marathi' },
        { code: 'gu', native: 'ગુજરાતી', english: 'Gujarati' },
        { code: 'pa', native: 'ਪੰਜਾਬੀ', english: 'Punjabi' },
        { code: 'th', native: 'ไทย', english: 'Thai' },
        { code: 'vi', native: 'Tiếng Việt', english: 'Vietnamese' },
        { code: 'id', native: 'Bahasa Indonesia', english: 'Indonesian' },
        { code: 'ms', native: 'Bahasa Melayu', english: 'Malay' },
        { code: 'fil', native: 'Filipino', english: 'Filipino' },
        { code: 'zh-Hans', native: '简体中文', english: 'Chinese (Simplified)' },
        { code: 'zh-Hant', native: '繁體中文', english: 'Chinese (Traditional)' },
        { code: 'ja', native: '日本語', english: 'Japanese' },
        { code: 'ko', native: '한국어', english: 'Korean' },
        { code: 'mn', native: 'Монгол', english: 'Mongolian' },
        { code: 'kk', native: 'Қазақша', english: 'Kazakh' },
        { code: 'uz', native: 'Oʻzbek', english: 'Uzbek' },
        { code: 'ky', native: 'Кыргызча', english: 'Kyrgyz' },
        { code: 'tg', native: 'Тоҷикӣ', english: 'Tajik' },
        { code: 'tk', native: 'Türkmençe', english: 'Turkmen' },
        { code: 'ne', native: 'नेपाली', english: 'Nepali' },
        { code: 'si', native: 'සිංහල', english: 'Sinhala' },
        { code: 'my', native: 'မြန်မာ', english: 'Burmese' },
        { code: 'km', native: 'ខ្មែរ', english: 'Khmer' },
        { code: 'lo', native: 'ລາວ', english: 'Lao' },
        { code: 'am', native: 'አማርኛ', english: 'Amharic' },
        { code: 'sw', native: 'Kiswahili', english: 'Swahili' },
        { code: 'af', native: 'Afrikaans', english: 'Afrikaans' },
        { code: 'is', native: 'Íslenska', english: 'Icelandic' },
        { code: 'ga', native: 'Gaeilge', english: 'Irish' },
        { code: 'eu', native: 'Euskara', english: 'Basque' },
        { code: 'ca', native: 'Català', english: 'Catalan' },
        { code: 'gl', native: 'Galego', english: 'Galician' }
    ];

    function loadSetting(key, fallback) {
        try {
            const raw = localStorage.getItem(key);
            if (raw === null || raw === undefined) return fallback;
            return JSON.parse(raw);
        } catch {
            return fallback;
        }
    }

    function saveSetting(key, value) {
        try {
            localStorage.setItem(key, JSON.stringify(value));
        } catch {
            return;
        }
    }

    function escapeHtml(value) {
        return (value || '').toString()
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#039;');
    }

    function setAppTheme(theme) {
        document.body.setAttribute('data-theme', theme);
    }

    function applyAppearanceSettings() {
        const nightMode = !!loadSetting('tg_settings.nightMode', true);
        const theme = loadSetting('tg_settings.theme', nightMode ? 'dark' : 'light');
        setAppTheme(theme);

        const scale = Number(loadSetting('tg_settings.scale', 100));
        const bubbleRadius = Number(loadSetting('tg_settings.bubbleRadius', 16));
        const textSize = Number(loadSetting('tg_settings.textSize', 14));
        const fontFamily = loadSetting('tg_settings.fontFamily', 'Roboto');

        document.documentElement.style.fontSize = `${16 * (scale / 100)}px`;
        document.documentElement.style.setProperty('--tg-bubble-radius', `${bubbleRadius}px`);
        document.documentElement.style.setProperty('--tg-message-font-size', `${textSize}px`);
        document.documentElement.style.setProperty('--tg-font-family', fontFamily);
    }

    function fileToDataUrl(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onerror = () => reject(new Error('Failed to read file'));
            reader.onload = () => resolve(reader.result);
            reader.readAsDataURL(file);
        });
    }

    function refreshProfileHeader(user) {
        const name = user.name || '-';
        const username = user.username ? `@${user.username}` : '';
        const email = user.email ? String(user.email) : '';
        const subtitle = username || email || 'в сети';
        const profileNft = getProfileNft(user);

        displayName = name;
        displayUsername = username;
        displaySubtitle = subtitle;

        if (nameEl) {
            const isPlus = !!getFluxPlusState(user).active;
            nameEl.innerHTML = `<span class="tg-name-with-badge"><span class="tg-name-text">${escapeHtml(name)}</span>${isPlus ? renderFluxPlusBadge() : ''}${renderProfileNftBadgeHtml(user)}</span>`;
        }
        if (subtitleEl) subtitleEl.textContent = subtitle;
        const profileCard = avatarEl ? avatarEl.closest('.settings-profile') : null;
        if (profileCard) {
            profileCard.classList.toggle('has-profile-nft', !!(profileNft && profileNft.backdropColor));
            if (profileNft && profileNft.backdropColor) {
                profileCard.style.setProperty('--tg-profile-nft-backdrop', profileNft.backdropColor);
            } else {
                profileCard.style.removeProperty('--tg-profile-nft-backdrop');
            }
        }
        if (avatarEl) {
            if (user.avatarDataUrl) {
                avatarEl.innerHTML = `<img class="user-avatar-img" src="${user.avatarDataUrl}" alt="avatar">`;
            } else {
                avatarEl.textContent = name && name !== '-' ? name.charAt(0).toUpperCase() : '?';
            }
            updatePinnedGiftsAroundAvatar(avatarEl, user);
        }
    }

    function buildRow({ icon, title, subtitle, rightText, chevron, controlHtml }) {
        const sub = subtitle ? `<div class="settings-row-sub">${subtitle}</div>` : '';
        const right = rightText ? `<div class="settings-row-right">${rightText}</div>` : '';
        const chev = chevron ? `<div class="settings-row-chevron">›</div>` : '';
        const control = controlHtml ? `<div class="settings-row-control">${controlHtml}</div>` : '';

        return `
            <div class="settings-row-item">
                <div class="settings-row-left">
                    ${icon ? `<div class="settings-row-icon">${icon}</div>` : ''}
                    <div class="settings-row-text">
                        <div class="settings-row-title">${title}</div>
                        ${sub}
                    </div>
                </div>
                <div class="settings-row-actions">
                    ${right}
                    ${control}
                    ${chev}
                </div>
            </div>
        `;
    }

    function buildToggle(settingKey, checked) {
        const isChecked = checked ? 'checked' : '';
        return `
            <label class="tg-toggle">
                <input type="checkbox" data-setting="${settingKey}" ${isChecked}>
                <span class="tg-toggle-ui"></span>
            </label>
        `;
    }

    function buildRange(settingKey, value, min, max, step) {
        return `
            <input class="tg-range" type="range" data-setting="${settingKey}" min="${min}" max="${max}" step="${step}" value="${value}">
        `;
    }

    function getDeviceSummary() {
        const ua = navigator.userAgent || '';
        const platform = navigator.platform || '';
        const language = navigator.language || '';
        const deviceMemory = navigator.deviceMemory ? `${navigator.deviceMemory} GB` : '';
        const cores = navigator.hardwareConcurrency ? `${navigator.hardwareConcurrency} cores` : '';
        const parts = [platform, language, deviceMemory, cores].filter(Boolean);
        return {
            ua,
            meta: parts.join(' • ')
        };
    }

    function getLocalIpBestEffort() {
        return new Promise((resolve) => {
            const RTCPeerConnection = window.RTCPeerConnection || window.webkitRTCPeerConnection || window.mozRTCPeerConnection;
            if (!RTCPeerConnection) {
                resolve(null);
                return;
            }

            const pc = new RTCPeerConnection({ iceServers: [] });
            pc.createDataChannel('');

            const ips = new Set();
            const timer = setTimeout(() => {
                try { pc.close(); } catch {}
                const ip = Array.from(ips)[0] || null;
                resolve(ip);
            }, 1200);

            pc.onicecandidate = (e) => {
                if (!e || !e.candidate || !e.candidate.candidate) return;
                const cand = e.candidate.candidate;
                const match = cand.match(/(\d{1,3}(?:\.\d{1,3}){3})/);
                if (match && match[1]) ips.add(match[1]);
            };

            pc.createOffer()
                .then((offer) => pc.setLocalDescription(offer))
                .catch(() => {
                    clearTimeout(timer);
                    try { pc.close(); } catch {}
                    resolve(null);
                });
        });
    }

    if (panelBodyEl) {
        panelBodyEl.addEventListener('change', async (e) => {
            const t = e.target;
            if (!t) return;
            if (!t.matches('input[type="file"][data-action]')) return;
            const action = t.getAttribute('data-action');
            const file = t.files && t.files[0];
            if (!file) return;

            if (action === 'profile-avatar') {
                try {
                    const dataUrl = await fileToDataUrl(file);
                    saveLocalAvatarOverride(currentUser, dataUrl);
                    const updated = updateCurrentUser({ avatarDataUrl: dataUrl });
                    if (updated) {
                        currentUser.avatarDataUrl = dataUrl;
                        refreshProfileHeader(updated);
                        const preview = document.getElementById('profile-avatar-preview');
                        if (preview) {
                            preview.innerHTML = `<img class="profile-avatar-img" src="${dataUrl}" alt="avatar">`;
                        }
                    }
                } catch (error) {
                    console.error('Failed to save profile avatar:', error);
                    notifyKey('failed_upload_avatar', 'error');
                }
                return;
            }
        });
    }

    function renderSection(sectionKey, opts) {
        const skipSync = !!(opts && opts.skipSync);
        const title = sectionTitles[sectionKey] || 'Настройки';
        if (panelTitleEl) panelTitleEl.textContent = title;

        if (!panelBodyEl) return;

        if (sectionKey === 'my_profile') {
            if (!skipSync) {
                syncMyGiftsFromServerBestEffort().then(() => {
                    const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
                    const key = active ? active.getAttribute('data-section') : null;
                    if (key === 'my_profile') renderSection('my_profile', { skipSync: true });
                });
            }

            const avatarDataUrl = currentUser.avatarDataUrl || '';
            const safeName = escapeHtml(currentUser.name || '');
            const safeUsername = escapeHtml(currentUser.username ? `@${currentUser.username}` : '');
            const gifts = getGiftsForUser(currentUser);
            const isPlus = !!getFluxPlusState(currentUser).active;
            const profileNft = getProfileNft(currentUser);
            const profileNftBadge = renderProfileNftBadgeHtml(currentUser);
            const profileBackdropStyle = profileNft && profileNft.backdropColor
                ? ` style="--tg-profile-nft-backdrop:${escapeHtml(profileNft.backdropColor)}"`
                : '';
            assignPatternsToExistingNfts(gifts);

            const giftsHtml = gifts.length
                ? gifts.map((g) => {
                    const isLimited = !!g.limited;
                    const remaining = getGiftRemaining(g);
                    const soldOut = isLimited && remaining !== null && remaining <= 0;

                    const giftId = g && g.giftId ? String(g.giftId) : '';
                    const cfg = giftId ? giftUpgradeCatalog[giftId] : null;
                    const up = cfg ? getEffectiveGiftUpgrade(g) : null;
                    const serialBadge = (up && up.locked && up.serial) ? `${String(up.serial)}/${String(cfg && cfg.serialTotalText ? cfg.serialTotalText : '')}` : '';

                    const backdrop = (cfg && up && up.locked)
                        ? (cfg.backdrops || []).find(b => String(b.id) === String(up.backdropId)) || (cfg.backdrops || [])[0]
                        : null;
                    const tileBackdrop = (backdrop && backdrop.color) ? String(backdrop.color) : '';
                    const tilePatternLayer = up && up.locked
                        ? renderGiftPatternLayer(up.patternSrc || defaultGiftPatternSrc)
                        : '';
                    const tileStyle = tileBackdrop
                        ? ` style="--tg-gift-tile-bg:${escapeHtml(tileBackdrop)}"`
                        : '';

                    const tileMeta = serialBadge
                        ? `<span class="tg-gift-tile-serial">${escapeHtml(serialBadge)}</span>`
                        : `
                            <span class="tg-gift-tile-avatar">${getGiftSenderMeta(g).avatarDataUrl
                                ? `<img class="tg-gift-tile-avatar-img" src="${getGiftSenderMeta(g).avatarDataUrl}" alt="avatar">`
                                : `<span class="tg-gift-tile-avatar-letter">${escapeHtml(getGiftSenderMeta(g).letter)}</span>`}</span>
                            <span class="tg-gift-tile-price"><span class="tg-currency-ic" aria-hidden="true">${STAR_HTML}</span> ${escapeHtml(String(g.price))}</span>
                        `;

                    return `
                        <button class="tg-gift-tile ${isLimited && soldOut ? 'is-soldout' : ''} ${tilePatternLayer ? 'has-pattern' : ''}" type="button" data-action="gift-view" data-gift-id="${escapeHtml(String(g.id))}"${tileStyle}>
                            ${tilePatternLayer}
                            <span class="tg-gift-tile-emoji">${renderGiftMedia(g, 'tg-gift-tile-emoji-media')}</span>
                            ${tileMeta}
                        </button>
                    `;
                }).join('')
                : `<div class="tg-profile-empty">Подарков пока нет</div>`;

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Так ваш профиль видят другие</div>
                    <div class="tg-profile-preview${profileNft && profileNft.backdropColor ? ' has-profile-nft' : ''}"${profileBackdropStyle}>
                        <div class="tg-profile-preview-avatar">
                            ${avatarDataUrl ? `<img class="tg-profile-preview-avatar-img" src="${avatarDataUrl}" alt="avatar">` : `<span class="tg-profile-preview-avatar-letter">${escapeHtml((currentUser.name || '?').charAt(0).toUpperCase())}</span>`}
                        </div>
                        <div class="tg-profile-preview-meta">
                            <div class="tg-profile-preview-name"><span class="tg-name-with-badge"><span class="tg-name-text">${safeName || 'Пользователь'}</span>${isPlus ? renderFluxPlusBadge() : ''}${profileNftBadge}</span></div>
                            ${safeUsername ? `<div class="tg-profile-preview-sub">${safeUsername}</div>` : ''}
                        </div>
                    </div>
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Подарки</div>
                    <div class="tg-profile-gifts tg-gifts-grid">
                        ${giftsHtml}
                    </div>
                </div>
            `;

            const previewAvatarEl = panelBodyEl.querySelector('.tg-profile-preview-avatar');
            updatePinnedGiftsAroundAvatar(previewAvatarEl, currentUser);
            return;
        }

        if (sectionKey === 'edit') {
            const avatarDataUrl = currentUser.avatarDataUrl || '';
            const safeName = escapeHtml(currentUser.name || '');
            const safeUsername = escapeHtml(currentUser.username || '');

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Профиль</div>
                    <div class="profile-editor">
                        <div class="profile-editor-avatar">
                            <div class="profile-avatar-preview" id="profile-avatar-preview">
                                ${avatarDataUrl ? `<img class="profile-avatar-img" src="${avatarDataUrl}" alt="avatar">` : `<span class="profile-avatar-letter">${escapeHtml((currentUser.name || '?').charAt(0).toUpperCase())}</span>`}
                            </div>
                            <div class="profile-avatar-actions">
                                <label class="tg-btn" for="profile-avatar-input">Выбрать аватар</label>
                                <input id="profile-avatar-input" class="profile-avatar-input" type="file" accept="image/*" data-action="profile-avatar">
                                <button class="tg-btn tg-btn-danger" type="button" data-action="profile-avatar-remove">Удалить</button>
                            </div>
                        </div>

                        <div class="profile-editor-fields">
                            <label class="profile-field">
                                <div class="profile-field-label">Имя</div>
                                <input class="tg-input" type="text" value="${safeName}" data-action="profile-name">
                            </label>
                            <label class="profile-field">
                                <div class="profile-field-label">Юзернейм</div>
                                <input class="tg-input" type="text" value="${safeUsername}" placeholder="username" data-action="profile-username">
                            </label>
                            <div class="profile-hint">Юзернейм должен быть уникальным.</div>
                            <button class="tg-btn" type="button" data-action="profile-save">Сохранить</button>
                        </div>
                    </div>
                </div>
            `;

            return;
        }

        if (sectionKey === 'appearance') {
            const nightMode = !!loadSetting('tg_settings.nightMode', true);
            const scale = loadSetting('tg_settings.scale', 100);
            const bubbleRadius = loadSetting('tg_settings.bubbleRadius', 16);
            const textSize = loadSetting('tg_settings.textSize', 14);
            const fontFamily = loadSetting('tg_settings.fontFamily', 'Roboto');
            applyAppearanceSettings();

            const themesHtml = `
                <div class="settings-theme-strip">
                    <button type="button" class="settings-theme-card" data-setting="tg_settings.theme" data-value="dark">
                        <div class="settings-theme-preview theme-dark"></div>
                        <div class="settings-theme-label">Dark</div>
                    </button>
                    <button type="button" class="settings-theme-card" data-setting="tg_settings.theme" data-value="light">
                        <div class="settings-theme-preview theme-light"></div>
                        <div class="settings-theme-label">Light</div>
                    </button>
                    <button type="button" class="settings-theme-card" data-setting="tg_settings.theme" data-value="midnight">
                        <div class="settings-theme-preview theme-midnight"></div>
                        <div class="settings-theme-label">Midnight</div>
                    </button>
                    <button type="button" class="settings-theme-card" data-setting="tg_settings.theme" data-value="slate">
                        <div class="settings-theme-preview theme-slate"></div>
                        <div class="settings-theme-label">Slate</div>
                    </button>
                </div>
            `;

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Темы</div>
                    ${themesHtml}
                </div>

                <div class="settings-panel-section">
                    ${buildRow({
                        title: 'Переключить на ночную тему',
                        subtitle: '',
                        controlHtml: buildToggle('tg_settings.nightMode', nightMode)
                    })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Интерфейс</div>
                    ${buildRow({ title: 'Масштаб по умолчанию', rightText: `${scale}%`, controlHtml: buildRange('tg_settings.scale', scale, 80, 130, 1) })}
                    ${buildRow({ title: 'Углы блоков с сообщениями', rightText: `${bubbleRadius}px`, controlHtml: buildRange('tg_settings.bubbleRadius', bubbleRadius, 0, 28, 1) })}
                    ${buildRow({ title: 'Размер текста сообщений', rightText: `${textSize}px`, controlHtml: buildRange('tg_settings.textSize', textSize, 12, 22, 1) })}
                    ${buildRow({
                        title: 'Семейство шрифтов',
                        rightText: escapeHtml(fontFamily),
                        chevron: true
                    })}
                    <div class="settings-panel-inline">
                        <select class="tg-select" data-setting="tg_settings.fontFamily">
                            <option value="Roboto" ${fontFamily === 'Roboto' ? 'selected' : ''}>По умолчанию (Roboto)</option>
                            <option value="Arial" ${fontFamily === 'Arial' ? 'selected' : ''}>Arial</option>
                            <option value="Segoe UI" ${fontFamily === 'Segoe UI' ? 'selected' : ''}>Segoe UI</option>
                            <option value="Tahoma" ${fontFamily === 'Tahoma' ? 'selected' : ''}>Tahoma</option>
                            <option value="Verdana" ${fontFamily === 'Verdana' ? 'selected' : ''}>Verdana</option>
                        </select>
                    </div>
                </div>
            `;
            return;
        }

        if (sectionKey === 'privacy') {
            const lastSeen = loadSetting('tg_settings.privacy.lastSeen', 'Все');
            const profilePhotos = loadSetting('tg_settings.privacy.photos', 'Все');
            const about = loadSetting('tg_settings.privacy.about', 'Все');
            const gifts = loadSetting('tg_settings.privacy.gifts', 'Все');
            const birthday = loadSetting('tg_settings.privacy.birthday', 'Никто');
            const forwarded = loadSetting('tg_settings.privacy.forwarded', 'Никто');
            const calls = loadSetting('tg_settings.privacy.calls', 'Все');
            const voice = loadSetting('tg_settings.privacy.voice', 'Никто');
            const messages = loadSetting('tg_settings.privacy.messages', 'Все');
            const invites = loadSetting('tg_settings.privacy.invites', 'Все');

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    ${buildRow({ title: 'Чёрный список', rightText: '0', chevron: true })}
                    ${buildRow({ title: 'Код-пароль', rightText: 'Отключены', chevron: true })}
                    ${buildRow({ title: 'Облачный пароль', rightText: 'Отключены', chevron: true })}
                    ${buildRow({ title: 'Автоудаление сообщений', rightText: 'Отключены', chevron: true })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Конфиденциальность</div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.lastSeen" data-value="${escapeHtml(lastSeen)}">
                        <div class="settings-row-left">
                            <div class="settings-row-text"><div class="settings-row-title">Время захода</div></div>
                        </div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(lastSeen)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.photos" data-value="${escapeHtml(profilePhotos)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Фотографии профиля</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(profilePhotos)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.about" data-value="${escapeHtml(about)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">О себе</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(about)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.gifts" data-value="${escapeHtml(gifts)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Подарки</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(gifts)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.birthday" data-value="${escapeHtml(birthday)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">День рождения</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(birthday)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.forwarded" data-value="${escapeHtml(forwarded)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Пересылка сообщений</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(forwarded)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.calls" data-value="${escapeHtml(calls)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Звонки</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(calls)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.voice" data-value="${escapeHtml(voice)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Голосовые сообщения</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(voice)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.messages" data-value="${escapeHtml(messages)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Сообщения</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(messages)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                    <div class="settings-row-item settings-action" data-action="privacy-cycle" data-setting="tg_settings.privacy.invites" data-value="${escapeHtml(invites)}">
                        <div class="settings-row-left"><div class="settings-row-text"><div class="settings-row-title">Приглашения</div></div></div>
                        <div class="settings-row-actions"><div class="settings-row-right">${escapeHtml(invites)}</div><div class="settings-row-chevron">›</div></div>
                    </div>
                </div>
            `;
            return;
        }

        if (sectionKey === 'stars') {
            const balance = getStarsBalanceForUser(currentUser);
            panelBodyEl.innerHTML = `
                <div class="stars-screen">
                    <button class="gift-open-btn" type="button" data-action="gift-open">Отправить подарок</button>
                    <div class="stars-hero">
                        <div class="stars-icon">⭐</div>
                        <div class="stars-subtitle">Звёзды Flux нужны для оплаты контента и услуг в мини-приложениях.</div>
                    </div>

                    <div class="stars-balance-card">
                        <div class="stars-balance-value"><span class="stars-balance-star">⭐</span> ${escapeHtml(formatStars(balance))}</div>
                        <div class="stars-balance-label">Ваш баланс</div>
                        <div class="stars-actions">
                            <div class="stars-actions-row">
                                <input class="tg-input" type="number" min="1" step="1" value="10000" data-setting="tg_settings.stars.addAmount">
                                <button class="stars-btn" type="button" data-action="stars-add">Получить</button>
                            </div>
                            <button class="stars-link" type="button" disabled>Купить звёзды</button>
                            <button class="stars-link" type="button" disabled>Подарить звёзды друзьям</button>
                        </div>
                    </div>

                    <div class="settings-panel-section">
                        ${buildRow({ title: 'Заработать звёзды', subtitle: 'Вы можете делиться ссылками на мини‑приложения и получать часть их дохода в звёздах.', chevron: true })}
                    </div>
                </div>
            `;
            return;
        }

        if (sectionKey === 'notifications') {
            const personalChats = !!loadSetting('tg_settings.notifications.personal', true);
            const groups = !!loadSetting('tg_settings.notifications.groups', true);
            const channels = !!loadSetting('tg_settings.notifications.channels', true);
            const inAppSound = !!loadSetting('tg_settings.notifications.sound', true);
            const showText = !!loadSetting('tg_settings.notifications.showText', true);
            const eventContactJoined = !!loadSetting('tg_settings.notifications.eventContactJoined', true);
            const eventPinned = !!loadSetting('tg_settings.notifications.eventPinned', true);

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Уведомления</div>
                    ${buildRow({ title: 'Личные чаты', subtitle: 'Включены', chevron: true, controlHtml: buildToggle('tg_settings.notifications.personal', personalChats) })}
                    ${buildRow({ title: 'Группы', subtitle: 'Включены', chevron: true, controlHtml: buildToggle('tg_settings.notifications.groups', groups) })}
                    ${buildRow({ title: 'Каналы', subtitle: 'Включены', chevron: true, controlHtml: buildToggle('tg_settings.notifications.channels', channels) })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">В приложении</div>
                    ${buildRow({ title: 'Звук', controlHtml: buildToggle('tg_settings.notifications.sound', inAppSound) })}
                    ${buildRow({ title: 'Показывать текст', controlHtml: buildToggle('tg_settings.notifications.showText', showText) })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">События</div>
                    ${buildRow({ title: 'Контакт присоединился к Flux', controlHtml: buildToggle('tg_settings.notifications.eventContactJoined', eventContactJoined) })}
                    ${buildRow({ title: 'Закреплённые сообщения', controlHtml: buildToggle('tg_settings.notifications.eventPinned', eventPinned) })}
                </div>
            `;
            return;
        }

        if (sectionKey === 'storage') {
            const autoDownload = !!loadSetting('tg_settings.storage.autoDownload', true);
            const autoPhoto = !!loadSetting('tg_settings.storage.photo', true);
            const autoVideo = !!loadSetting('tg_settings.storage.video', true);
            const autoFiles = !!loadSetting('tg_settings.storage.files', true);
            const streaming = !!loadSetting('tg_settings.storage.streaming', true);
            const savePath = loadSetting('tg_settings.storage.savePath', 'C:/Users/user/Downloads/Flux');
            const tempFolder = !!loadSetting('tg_settings.storage.tempFolder', false);

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Использование сети и кэша</div>
                    ${buildRow({ title: 'Использование памяти', rightText: '0 MB', chevron: true })}
                    ${buildRow({ title: 'Использование трафика', rightText: '0 MB', chevron: true })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Автозагрузка медиа</div>
                    ${buildRow({ title: 'Загружать автоматически', controlHtml: buildToggle('tg_settings.storage.autoDownload', autoDownload) })}
                    ${buildRow({ title: 'Фото', subtitle: 'Включено для всех чатов', controlHtml: buildToggle('tg_settings.storage.photo', autoPhoto) })}
                    ${buildRow({ title: 'Видео', subtitle: 'До 10.0 МБ для всех чатов', controlHtml: buildToggle('tg_settings.storage.video', autoVideo) })}
                    ${buildRow({ title: 'Файлы', subtitle: 'До 3.0 МБ для всех чатов', controlHtml: buildToggle('tg_settings.storage.files', autoFiles) })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Путь для сохранения</div>
                    ${buildRow({ title: 'Временная папка', controlHtml: buildToggle('tg_settings.storage.tempFolder', tempFolder) })}
                    <div class="settings-panel-inline">
                        <input class="tg-input" type="text" data-setting="tg_settings.storage.savePath" value="${escapeHtml(savePath)}">
                    </div>
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Стриминг</div>
                    ${buildRow({ title: 'Стриминг аудиофайлов и видео', controlHtml: buildToggle('tg_settings.storage.streaming', streaming) })}
                </div>
            `;
            return;
        }

        if (sectionKey === 'power') {
            const stickerAnim = !!loadSetting('tg_settings.power.stickers', true);
            const emojiAnim = !!loadSetting('tg_settings.power.emoji', true);
            const autoplayVideo = !!loadSetting('tg_settings.power.autoplayVideo', true);
            const autoplayGif = !!loadSetting('tg_settings.power.autoplayGif', true);
            const soundAnim = !!loadSetting('tg_settings.power.soundAnim', true);
            const transparency = !!loadSetting('tg_settings.power.transparency', true);
            const animEffects = !!loadSetting('tg_settings.power.effects', true);

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Параметры энергосбережения</div>
                    ${buildRow({ title: 'Анимация стикеров', rightText: stickerAnim ? '2/2' : '0/2', controlHtml: buildToggle('tg_settings.power.stickers', stickerAnim) })}
                    ${buildRow({ title: 'Анимация эмодзи', rightText: emojiAnim ? '2/2' : '0/2', controlHtml: buildToggle('tg_settings.power.emoji', emojiAnim) })}
                    ${buildRow({ title: 'Автозапуск видео', controlHtml: buildToggle('tg_settings.power.autoplayVideo', autoplayVideo) })}
                    ${buildRow({ title: 'Автозапуск GIF', controlHtml: buildToggle('tg_settings.power.autoplayGif', autoplayGif) })}
                    ${buildRow({ title: 'Анимации звонков', controlHtml: buildToggle('tg_settings.power.soundAnim', soundAnim) })}
                    ${buildRow({ title: 'Прозрачность', controlHtml: buildToggle('tg_settings.power.transparency', transparency) })}
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Эффекты</div>
                    ${buildRow({ title: 'Эффекты анимации', controlHtml: buildToggle('tg_settings.power.effects', animEffects) })}
                </div>
            `;
            return;
        }

        if (sectionKey === 'devices') {
            const deviceSummary = getDeviceSummary();
            const deviceName = loadSetting('tg_settings.devices.name', 'This device');
            const ipCached = loadSetting('tg_settings.devices.ip', null);

            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Это устройство</div>
                    <div class="device-card">
                        <div class="device-card-title">${escapeHtml(deviceName)}</div>
                        <div class="device-card-sub">${escapeHtml(deviceSummary.meta || deviceSummary.ua)}</div>
                        <div class="device-card-sub">IP: <span id="device-ip">${escapeHtml(ipCached || 'Получение...')}</span></div>
                        <div class="device-card-actions">
                            <button class="tg-btn" type="button" data-action="rename-device">Переименовать</button>
                            <button class="tg-btn tg-btn-danger" type="button" data-action="end-sessions">Завершить все другие сеансы</button>
                        </div>
                    </div>
                </div>

                <div class="settings-panel-section">
                    <div class="settings-panel-section-title">Активные сеансы</div>
                    <div class="device-list" id="device-sessions"></div>
                </div>
            `;

            const sessionsEl = document.getElementById('device-sessions');
            if (sessionsEl) {
                const sessions = loadSetting('tg_settings.devices.sessions', [
                    { name: 'Samsung Galaxy A56 5G', app: 'Flux Android 12.1.1', location: 'Odesa, Ukraine', time: '12:25', ip: 'Unknown' },
                    { name: 'Samsung Galaxy M31', app: 'Flux Android 11.5.3', location: 'Odesa, Ukraine', time: '06 июл.', ip: 'Unknown' }
                ]);

                sessionsEl.innerHTML = sessions.map((s) => `
                    <div class="device-session">
                        <div class="device-session-title">${escapeHtml(s.name)}</div>
                        <div class="device-session-sub">${escapeHtml(s.app)}</div>
                        <div class="device-session-sub">${escapeHtml(s.location)} • ${escapeHtml(s.time)} • IP: ${escapeHtml(s.ip || 'Unknown')}</div>
                    </div>
                `).join('');
            }

            getLocalIpBestEffort().then((ip) => {
                const ipValue = ip || 'Недоступен';
                saveSetting('tg_settings.devices.ip', ipValue);
                const ipEl = document.getElementById('device-ip');
                if (ipEl) ipEl.textContent = ipValue;
            });

            return;
        }

        if (sectionKey === 'language') {
            const selected = loadSetting('tg_settings.language', 'ru');
            panelBodyEl.innerHTML = `
                <div class="settings-panel-section">
                    <div class="settings-search">
                        <input class="tg-input" type="text" placeholder="Поиск" data-action="lang-search" value="">
                    </div>
                    <div class="lang-list" id="lang-list"></div>
                </div>
            `;

            const listEl = document.getElementById('lang-list');
            const renderList = (filterValue) => {
                if (!listEl) return;
                const q = (filterValue || '').toString().trim().toLowerCase();
                const items = languages.filter((l) => {
                    const a = `${l.native} ${l.english} ${l.code}`.toLowerCase();
                    return !q || a.includes(q);
                });
                listEl.innerHTML = items.map((l) => {
                    const checked = l.code === selected ? 'checked' : '';
                    return `
                        <label class="lang-item">
                            <input type="radio" name="tg-lang" value="${escapeHtml(l.code)}" data-setting="tg_settings.language" ${checked}>
                            <span class="lang-radio"></span>
                            <span class="lang-text">
                                <span class="lang-native">${escapeHtml(l.native)}</span>
                                <span class="lang-english">${escapeHtml(l.english)}</span>
                            </span>
                        </label>
                    `;
                }).join('');
            };

            renderList('');
            return;
        }

        if (sectionKey === 'fluxplus') {
            renderFluxPlusModal();
            return;
        }

        panelBodyEl.innerHTML = `<div class="settings-panel-placeholder">Раздел в разработке</div>`;
    }

    function setActiveMenuItem(targetBtn) {
        if (!menuEl) return;
        const all = menuEl.querySelectorAll('.settings-menu-item');
        all.forEach(btn => btn.classList.remove('is-active'));
        targetBtn.classList.add('is-active');
    }

    if (menuEl) {
        menuEl.addEventListener('click', (e) => {
            const btn = e.target.closest('.settings-menu-item');
            if (!btn) return;
            const sectionKey = btn.getAttribute('data-section');
            if (!sectionKey) return;
            setActiveMenuItem(btn);
            renderSection(sectionKey);
            setSettingsPanelOpen(true);
        });
    }

    function settingsBack() {
        setSettingsPanelOpen(false);
    }

    if (panelBodyEl) {
        panelBodyEl.addEventListener('input', (e) => {
            const t = e.target;
            if (!t) return;

            if (t.matches('[data-action="lang-search"]')) {
                const listEl = document.getElementById('lang-list');
                if (!listEl) return;
                const q = (t.value || '').toString().trim().toLowerCase();
                const selected = loadSetting('tg_settings.language', 'ru');
                const items = languages.filter((l) => {
                    const a = `${l.native} ${l.english} ${l.code}`.toLowerCase();
                    return !q || a.includes(q);
                });
                listEl.innerHTML = items.map((l) => {
                    const checked = l.code === selected ? 'checked' : '';
                    return `
                        <label class="lang-item">
                            <input type="radio" name="tg-lang" value="${escapeHtml(l.code)}" data-setting="tg_settings.language" ${checked}>
                            <span class="lang-radio"></span>
                            <span class="lang-text">
                                <span class="lang-native">${escapeHtml(l.native)}</span>
                                <span class="lang-english">${escapeHtml(l.english)}</span>
                            </span>
                        </label>
                    `;
                }).join('');
                return;
            }

            if (t.matches('input[type="range"][data-setting]')) {
                const key = t.getAttribute('data-setting');
                const num = Number(t.value);
                saveSetting(key, num);
                const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
                const sectionKey = active ? active.getAttribute('data-section') : null;
                if (sectionKey) renderSection(sectionKey);
            }

            if (t.matches('input[type="text"][data-setting], select[data-setting]')) {
                const key = t.getAttribute('data-setting');
                saveSetting(key, t.value);
            }
        });

        panelBodyEl.addEventListener('change', (e) => {
            const t = e.target;
            if (!t) return;

            if (t.matches('input[type="checkbox"][data-setting]')) {
                const key = t.getAttribute('data-setting');
                saveSetting(key, !!t.checked);
                if (key === 'tg_settings.nightMode') {
                    const theme = t.checked ? 'dark' : 'light';
                    saveSetting('tg_settings.theme', theme);
                    applyAppearanceSettings();
                }
                return;
            }

            if (t.matches('input[type="radio"][data-setting]')) {
                const key = t.getAttribute('data-setting');
                saveSetting(key, t.value);
                return;
            }

            if (t.matches('select[data-setting]')) {
                const key = t.getAttribute('data-setting');
                saveSetting(key, t.value);
                applyAppearanceSettings();
                return;
            }
        });

        panelBodyEl.addEventListener('click', async (e) => {
            const btn = e.target.closest('button[data-setting][data-value]');
            if (btn) {
                const key = btn.getAttribute('data-setting');
                const value = btn.getAttribute('data-value');
                if (key && value) {
                    saveSetting(key, value);
                    if (key === 'tg_settings.theme') applyAppearanceSettings();
                    const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
                    const sectionKey = active ? active.getAttribute('data-section') : null;
                    if (sectionKey) renderSection(sectionKey);
                }
                return;
            }

            const actionBtn = e.target.closest('button[data-action]');
            if (!actionBtn) return;
            const action = actionBtn.getAttribute('data-action');

            if (action === 'profile-save') {
                const nameInput = panelBodyEl.querySelector('[data-action="profile-name"]');
                const usernameInput = panelBodyEl.querySelector('[data-action="profile-username"]');
                const nextName = nameInput ? (nameInput.value || '').trim() : '';
                const nextUsernameRaw = usernameInput ? (usernameInput.value || '').trim() : '';
                const nextUsername = nextUsernameRaw.replace(/^@/, '');

                if (!nextName) {
                    notifyKey('enter_name', 'error');
                    return;
                }

                const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
                const session = validateSession();
                const myId = session ? session.userId : null;
                if (myId && nextUsername) {
                    const taken = users.some(u => u.id !== myId && (u.username || '').toLowerCase() === nextUsername.toLowerCase());
                    if (taken) {
                        notifyKey('username_taken', 'error');
                        return;
                    }
                }

                const updated = updateCurrentUser({
                    name: nextName,
                    username: nextUsername
                });
                if (updated) {
                    currentUser = updated;
                    refreshProfileHeader(updated);
                    notifyKey('saved', 'success');
                }
                return;
            }

            if (action === 'profile-avatar-remove') {
                try {
                    saveLocalAvatarOverride(currentUser, null);
                } catch (error) {
                    console.error('Failed to remove saved avatar:', error);
                    notifyKey('failed_upload_avatar', 'error');
                    return;
                }
                const updated = updateCurrentUser({ avatarDataUrl: null });
                if (updated) {
                    currentUser = updated;
                    refreshProfileHeader(updated);
                    const preview = document.getElementById('profile-avatar-preview');
                    if (preview) {
                        preview.innerHTML = `<span class="profile-avatar-letter">${escapeHtml((updated.name || '?').charAt(0).toUpperCase())}</span>`;
                    }
                }
                return;
            }

            if (action === 'rename-device') {
                const currentName = loadSetting('tg_settings.devices.name', 'This device');
                const next = window.prompt('Название устройства', currentName);
                if (next && next.trim()) {
                    saveSetting('tg_settings.devices.name', next.trim());
                    const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
                    const sectionKey = active ? active.getAttribute('data-section') : null;
                    if (sectionKey) renderSection(sectionKey);
                }
            }
            if (action === 'end-sessions') {
                saveSetting('tg_settings.devices.sessions', []);
                const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
                const sectionKey = active ? active.getAttribute('data-section') : null;
                if (sectionKey) renderSection(sectionKey);
            }

            if (action === 'stars-add') {
                const amountRaw = loadSetting('tg_settings.stars.addAmount', 10000);
                const amount = Math.max(1, Math.floor(Number(amountRaw) || 0));
                const current = getStarsBalanceForUser(currentUser);
                const next = current + amount;
                setStarsBalanceForUser(currentUser, next);
                refreshStarsMenu();
                renderSection('stars');
            }

            if (action === 'gift-open') {
                giftFlow = { recipient: null, gift: null };
                renderRecipientModal('');
            }
        });

        panelBodyEl.addEventListener('click', (e) => {
            const row = e.target.closest('.settings-action[data-action="privacy-cycle"]');
            if (!row) return;
            const key = row.getAttribute('data-setting');
            const currentValue = row.getAttribute('data-value');
            if (!key) return;
            const next = nextPrivacyValue(currentValue);
            saveSetting(key, next);
            const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
            const sectionKey = active ? active.getAttribute('data-section') : null;
            if (sectionKey) renderSection(sectionKey);
        });
    }

    document.addEventListener('click', async (e) => {
        const t = e.target;
        document.querySelectorAll('.tg-gift-pin-menu.is-open').forEach((menu) => {
            if (menu.contains(t)) return;
            menu.classList.remove('is-open');
            const trigger = menu.querySelector('.tg-gift-pin-menu-trigger');
            const items = menu.querySelector('.tg-gift-pin-menu-items');
            if (trigger) trigger.setAttribute('aria-expanded', 'false');
            if (items) items.hidden = true;
        });

        const actionEl = t && t.closest ? t.closest('[data-action]') : null;
        if (!actionEl) return;
        const action = actionEl.getAttribute('data-action');

        if (action === 'gift-pin-menu-toggle') {
            const menu = actionEl.closest('.tg-gift-pin-menu');
            const items = menu && menu.querySelector('.tg-gift-pin-menu-items');
            if (!menu || !items) return;
            const isOpen = !menu.classList.contains('is-open');
            menu.classList.toggle('is-open', isOpen);
            items.hidden = !isOpen;
            actionEl.setAttribute('aria-expanded', String(isOpen));
            return;
        }

        if (action === 'profile-nft-open') {
            const id = actionEl.getAttribute('data-gift-id');
            const gift = getGiftsForUser(currentUser).find(item => String(item.id) === String(id));
            if (!gift) return;
            if (isGiftUpgradable(gift) && isGiftUpgradeLocked(gift)) renderGiftUpgradeModal(gift);
            else renderGiftViewModal(gift);
            return;
        }

        if (action === 'pinned-gift-open') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;

            if (isGiftUpgradable(found) && isGiftUpgradeLocked(found)) {
                renderGiftUpgradeModal(found);
                return;
            }
            renderGiftViewModal(found);
            return;
        }

        if (action === 'gift-close') {
            closeModal();
        }

        if (action === 'fluxplus-close') {
            closeModal();
        }

        if (action === 'fluxplus-subscribe') {
            const tierRaw = actionEl.getAttribute('data-tier');
            const tier = (tierRaw === 'go' || tierRaw === 'plus' || tierRaw === 'premium') ? tierRaw : 'plus';

            const st = getFluxPlusState(currentUser);
            const wasActive = !!st.active;
            const wasRewarded = !!st.rewarded;

            if (!wasRewarded) {
                const rewardRaw = loadSetting('tg_settings.fluxplus.reward', 100000);
                const reward = Math.max(1, Math.floor(Number(rewardRaw) || 0));
                const current = getStarsBalanceForUser(currentUser);
                const next = current + reward;
                setStarsBalanceForUser(currentUser, next);
                refreshStarsMenu();
            }

            setFluxPlusState(currentUser, { active: true, rewarded: true, tier });
            refreshProfileHeader(currentUser);
            notifyKey('saved', 'success');
            renderFluxPlusModal();

            const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
            const sectionKey = active ? active.getAttribute('data-section') : null;
            if (sectionKey === 'stars') renderSection('stars');
            if (sectionKey === 'my_profile') renderSection('my_profile');
            return;
        }

        if (action === 'gift-view') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;

            if (isGiftUpgradable(found) && isGiftUpgradeLocked(found)) {
                renderGiftUpgradeModal(found);
                return;
            }

            renderGiftViewModal(found);
        }

        if (action === 'gift-upgrade-open') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;
            renderGiftUpgradeModal(found);
        }

        if (action === 'gift-upgrade-back') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;
            if (isGiftUpgradable(found) && isGiftUpgradeLocked(found)) {
                renderGiftViewModal(found);
                return;
            }
            renderGiftViewModal(found);
        }

        if (action === 'gift-upgrade-set') {
            const id = actionEl.getAttribute('data-gift-id');
            const type = actionEl.getAttribute('data-upgrade-type');
            const nextId = actionEl.getAttribute('data-upgrade-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;
            if (!isGiftUpgradable(found)) return;
            if (isGiftUpgradeLocked(found)) {
                renderGiftUpgradeModal(found);
                return;
            }

            if (type === 'model') saveGiftUpgrade(found, { modelId: nextId });
            if (type === 'backdrop') saveGiftUpgrade(found, { backdropId: nextId });
            if (type === 'symbol') saveGiftUpgrade(found, { symbolId: nextId });

            refreshProfileNft(currentUser, found);
            refreshProfileHeader(currentUser);
            renderGiftUpgradeModal(found);
            renderSection('my_profile');
        }

        if (action === 'gift-upgrade-commit') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;
            if (!isGiftUpgradable(found)) return;
            if (isGiftUpgradeLocked(found)) {
                renderGiftUpgradeModal(found);
                return;
            }

            const giftId = found && found.giftId ? String(found.giftId) : '';
            const cfg = giftId ? giftUpgradeCatalog[giftId] : null;
            if (!cfg) return;
            const up = getEffectiveGiftUpgrade(found);
            const serial = up && up.serial ? up.serial : allocateGiftSerial(giftId);

            const modelPool = Array.isArray(cfg.models)
                ? cfg.models.filter(m => m && String(m.id) !== 'default')
                : [];
            const pickedModel = pickWeightedByRarity(modelPool.length ? modelPool : cfg.models);
            const pickedBackdrop = pickWeightedByRarity(cfg.backdrops);
            const pickedSymbol = pickWeightedByRarity(cfg.symbols);
            const pickedPatternSrc = await getRandomGiftPatternSrc();

            saveGiftUpgrade(found, {
                modelId: pickedModel && pickedModel.id ? String(pickedModel.id) : (up.modelId || null),
                backdropId: pickedBackdrop && pickedBackdrop.id ? String(pickedBackdrop.id) : (up.backdropId || null),
                symbolId: pickedSymbol && pickedSymbol.id ? String(pickedSymbol.id) : (up.symbolId || null),
                patternSrc: pickedPatternSrc,
                locked: true,
                serial: serial || null,
            });
            refreshPinnedGiftImage(currentUser, found);
            refreshProfileNft(currentUser, found);

            renderGiftUpgradeModal(found);
            renderSection('my_profile');
        }

        if (action === 'gift-view-ok') {
            closeModal();
        }

        if (action === 'gift-toggle-pin') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(gift => String(gift.id) === String(id));
            if (!found || (found.isHidden && !isGiftPinned(currentUser, found))) return;
            if (!togglePinnedGift(currentUser, found)) {
                notifyKey('pinned_gifts_limit', 'error');
                return;
            }
            if (isGiftUpgradeLocked(found)) renderGiftUpgradeModal(found);
            else renderGiftViewModal(found);
            refreshProfileHeader(currentUser);
            updatePinnedGiftsAroundAvatar(avatarEl, currentUser);
            renderSection('my_profile');
        }

        if (action === 'gift-toggle-profile-nft') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(gift => String(gift.id) === String(id));
            if (!found || !isGiftUpgradable(found) || (found.isHidden && !isProfileNft(currentUser, found))) return;
            if (!saveProfileNft(currentUser, isProfileNft(currentUser, found) ? null : found)) {
                notifyKey('pinned_gifts_limit', 'error');
                return;
            }
            refreshProfileHeader(currentUser);
            updatePinnedGiftsAroundAvatar(avatarEl, currentUser);
            if (isGiftUpgradeLocked(found)) renderGiftUpgradeModal(found);
            else renderGiftViewModal(found);
            renderSection('my_profile');
            return;
        }

        if (action === 'gift-toggle-visibility') {
            const id = actionEl.getAttribute('data-gift-id');
            const gifts = getGiftsForUser(currentUser);
            const found = gifts.find(g => String(g.id) === String(id));
            if (!found) return;
            updateGiftForUser(currentUser, id, { isHidden: !found.isHidden });
            const updated = { ...found, isHidden: !found.isHidden };
            if (updated.isHidden && isProfileNft(currentUser, found)) saveProfileNft(currentUser, null);
            renderGiftViewModal(updated);
            refreshProfileHeader(currentUser);
            updatePinnedGiftsAroundAvatar(avatarEl, currentUser);
            renderSection('my_profile');
        }

        if (action === 'gift-select-recipient') {
            const id = actionEl.getAttribute('data-user-id');
            const found = giftRecipientCandidates.find(u => String(u.id) === String(id));
            if (!found) return;
            giftFlow.recipient = found;
            giftFlow.gift = null;
            await renderGiftGridModal();
        }

        if (action === 'gift-select-gift') {
            const id = actionEl.getAttribute('data-gift-id');
            const gift = starsGifts.find(g => g.id === id);
            if (!gift) return;

            if (gift.limited) {
                let remaining = getGiftRemaining(gift);
                if (remaining === null) {
                    remaining = await fetchGiftStockRemote(gift).catch(() => null);
                }
                if (remaining !== null && remaining <= 0) {
                    notifyKey('sold_out', 'error');
                    return;
                }
            }

            giftFlow.gift = gift;
            giftFlow.quantity = 1;
            renderGiftConfirmModal();
        }

        if (action === 'gift-quantity') {
            if (!giftFlow.gift) return;
            const delta = Math.floor(Number(actionEl.getAttribute('data-delta')) || 0);
            giftFlow.quantity = Math.max(1, Math.floor(Number(giftFlow.quantity) || 1) + delta);
            renderGiftConfirmModal();
        }

        if (action === 'gift-pay') {
            if (!giftFlow.recipient || !giftFlow.gift) return;
            const balance = getStarsBalanceForUser(currentUser);
            const price = Number(giftFlow.gift.price) || 0;
            const quantity = Math.max(1, Math.floor(Number(giftFlow.quantity) || 1));
            const totalPrice = price * quantity;

            if (giftFlow.gift.limited) {
                let remaining = getGiftRemaining(giftFlow.gift);
                if (remaining === null) {
                    remaining = await fetchGiftStockRemote(giftFlow.gift).catch(() => null);
                }
                if (remaining !== null && remaining < quantity) {
                    notifyKey('sold_out', 'error');
                    return;
                }
            }

            if (balance < totalPrice) {
                notifyKey('not_enough_stars', 'error');
                return;
            }

            const message = loadSetting('tg_settings.gifts.message', '');
            const hideName = !!loadSetting('tg_settings.gifts.hideName', false);

            if (giftFlow.gift && giftFlow.gift.limited) {
                try {
                    const consumed = await consumeGiftRemote(giftFlow.gift, quantity);
                    if (consumed.soldOut) {
                        notifyKey('sold_out', 'error');
                        return;
                    }
                } catch {
                    notifyKey('sold_out', 'error');
                    return;
                }
            }

            if (getApiBase()) {
                try {
                    for (let i = 0; i < quantity; i++) {
                        await sendGiftRemote(giftFlow.recipient, giftFlow.gift, message, hideName);
                    }
                } catch (e) {
                    notifyKey('failed_send_gift', 'error');
                    return;
                }
            }

            setStarsBalanceForUser(currentUser, balance - totalPrice);
            for (let i = 0; i < quantity; i++) {
                saveGiftTransaction(currentUser, giftFlow.recipient, giftFlow.gift, message, hideName);
            }
            refreshStarsMenu();
            closeModal();

            const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
            const sectionKey = active ? active.getAttribute('data-section') : null;
            if (sectionKey === 'stars') renderSection('stars');
            notifyKey('gift_sent', 'success');
        }
    });

    document.addEventListener('input', (e) => {
        const t = e.target;
        if (!t) return;
        const action = t.getAttribute && t.getAttribute('data-action');
        if (action === 'gift-quantity-input') {
            const quantity = Math.max(1, Math.floor(Number(t.value) || 1));
            giftFlow.quantity = quantity;
            return;
        }
        if (action !== 'gift-search') return;

        if (giftSearchTimer) clearTimeout(giftSearchTimer);
        const value = t.value;
        giftSearchTimer = setTimeout(() => {
            updateRecipientListInModal(value);
        }, 150);
    });

    document.addEventListener('change', (e) => {
        const t = e.target;
        if (!t) return;
        const action = t.getAttribute && t.getAttribute('data-action');
        if (action !== 'gift-quantity-input') return;
        giftFlow.quantity = Math.max(1, Math.floor(Number(t.value) || 1));
        renderGiftConfirmModal();
    });

    (async () => {
        currentUser = await getCurrentUser();
        if (!currentUser) {
            window.location.href = 'auth.html';
            return;
        }

        refreshProfileHeader(currentUser);

        applyAppearanceSettings();
        refreshStarsMenu();
        const profileMenuItem = menuEl && menuEl.querySelector('[data-section="my_profile"]');
        if (profileMenuItem) setActiveMenuItem(profileMenuItem);
        renderSection('my_profile');

        syncPanelBackBtnVisibility();
        if (isMobileLayout()) {
            setSettingsPanelOpen(true);
        }
    })();

    window.addEventListener('resize', () => {
        syncPanelBackBtnVisibility();
        if (!isMobileLayout()) {
            document.body.classList.remove('is-settings-panel-open');
        } else {
            setSettingsPanelOpen(true);
        }
    });

    window.grantStars = (username, amount) => {
        const u = (username || '').toString().trim().replace(/^@/, '');
        const n = Number(amount);
        if (!u) {
            console.error('Usage: grantStars("@username", 10)');
            return;
        }
        if (!Number.isFinite(n)) {
            console.error('Amount must be a number');
            return;
        }

        const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
        const target = users.find(us => (us.username || '').toLowerCase() === u.toLowerCase());
        if (!target) {
            console.error('User not found:', u);
            return;
        }

        const key = `tg_stars:${target.id}`;
        const current = Number(loadSetting(key, 0)) || 0;
        const next = Math.max(0, current + n);
        saveSetting(key, next);

        console.log(`Stars updated for @${u}: ${current} -> ${next}`);
        if (target.id === currentUser.id) {
            refreshStarsMenu();
            const active = menuEl ? menuEl.querySelector('.settings-menu-item.is-active') : null;
            const sectionKey = active ? active.getAttribute('data-section') : null;
            if (sectionKey === 'stars') renderSection('stars');
        }
    };

    window.logout = logout;
    window.goBack = goBack;
    window.settingsBack = settingsBack;
});
