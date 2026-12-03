document.addEventListener('DOMContentLoaded', () => {
    function escapeHtml(text) {
        const s = (text ?? '').toString();
        return s
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#39;');
    }

    function getApiBase() {
        const b = (window.API_BASE || '').toString().trim();
        return b;
    }

    function loadLocalUserBySession() {
        const session = validateSession();
        if (!session || !session.userId) return null;
        try {
            const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
            const list = Array.isArray(users) ? users : [];
            return list.find(u => String(u.id) === String(session.userId)) || null;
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

    // Authentication check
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

    async function getCurrentUser() {
        const session = validateSession();
        if (!session) return null;

        if (!getApiBase()) {
            return applyLocalAvatarOverride(loadLocalUserBySession());
        }

        if (!session.token) return null;
        try {
            const resp = await fetch(`${getApiBase()}/api/me`, {
                headers: { Authorization: `Bearer ${session.token}` }
            });
            const data = await resp.json().catch(() => ({}));
            if (!resp.ok) {
                if (resp.status === 401 || resp.status === 403) {
                    localStorage.removeItem('telegramSession');
                }
                return null;
            }
            return applyLocalAvatarOverride(data.user || null);
        } catch {
            return applyLocalAvatarOverride(loadLocalUserBySession());
        }
    }
    
    function logout() {
        localStorage.removeItem('telegramSession');
        window.location.href = 'auth.html';
    }

    function getToken() {
        const s = validateSession();
        return s && s.token ? s.token : '';
    }
    
    (async () => {
        // Check authentication
        const currentUser = await getCurrentUser();
        if (!currentUser) {
            window.location.href = 'auth.html';
            return;
        }

    function loadJson(key, fallback) {
        try {
            const raw = localStorage.getItem(key);
            if (raw === null || raw === undefined) return fallback;
            return JSON.parse(raw);
        } catch {
            return fallback;
        }
    }

    function saveJson(key, value) {
        try {
            localStorage.setItem(key, JSON.stringify(value));
        } catch {
            return;
        }
    }

    function getProfileNftForUser(user) {
        if (!user || !user.id) return null;
        const selected = loadJson(`tg_profile_nft:${user.id}`, null);
        const giftId = selected && typeof selected === 'object'
            ? String(selected.id || '')
            : String(selected || '');
        if (!giftId) return null;

        const gifts = loadJson(`tg_gifts:${user.id}`, []);
        const gift = Array.isArray(gifts)
            ? gifts.find(item => String(item.id) === giftId && !item.isHidden)
            : null;
        if (!gift) return null;

        let src = (selected && typeof selected === 'object' && selected.imageSrc
            ? selected.imageSrc
            : gift.imageSrc || '').toString().trim();
        if (!src && gift.giftId) src = `assets/gifts/${String(gift.giftId)}.png`;
        if (src.indexOf('assets/gifts/') !== 0) {
            try {
                if (new URL(src).protocol !== 'https:') src = '';
            } catch {
                src = '';
            }
        }

        let backdropColor = selected && typeof selected === 'object' && selected.backdropColor
            ? String(selected.backdropColor)
            : '';
        if (!/^#[0-9a-f]{6}$/i.test(backdropColor)) backdropColor = '';
        if (!backdropColor) {
            try {
                const upgrade = JSON.parse(localStorage.getItem(`tg_gift_upgrade:${giftId}`) || 'null');
                const backdropMap = {
                    onyx_black: '#0d0f12',
                    midnight_blue: '#0b1b3a',
                    emerald: '#064e3b',
                    crimson: '#3f0a0a',
                    sunset: '#3b1d0a',
                };
                if (upgrade && upgrade.backdropId) backdropColor = backdropMap[String(upgrade.backdropId)] || '';
            } catch {
                backdropColor = '';
            }
        }
        return src ? { id: giftId, src, backdropColor } : null;
    }

    function renderPinnedGiftOrbitHtml(user) {
        if (!user || !user.id) return '';
        const pinned = loadJson(`tg_pinned_gifts:${user.id}`, []);
        const gifts = loadJson(`tg_gifts:${user.id}`, []);
        if (!Array.isArray(pinned) || !Array.isArray(gifts)) return '';
        const profileNft = getProfileNftForUser(user);

        const pinnedItems = pinned
            .filter(entry => !profileNft || !entry || String(entry.id) !== profileNft.id)
            .slice(0, 10)
            .map(entry => {
            if (!entry || !entry.id) return '';
            const gift = gifts.find(item => String(item.id) === String(entry.id));
            if (!gift || gift.isHidden) return '';
            let src = (entry.imageSrc || gift.imageSrc || '').toString().trim();
            if (!src && gift.giftId) src = `assets/gifts/${String(gift.giftId)}.png`;
            if (src.indexOf('assets/gifts/') !== 0) {
                try {
                    if (new URL(src).protocol !== 'https:') src = '';
                } catch {
                    src = '';
                }
            }
            if (!src) return '';

            let backdropColor = entry.backdropColor ? String(entry.backdropColor) : '';
            if (!backdropColor) {
                try {
                    const upgrade = JSON.parse(localStorage.getItem(`tg_gift_upgrade:${String(gift.id)}`) || 'null');
                    const backdropMap = {
                        onyx_black: '#0d0f12',
                        midnight_blue: '#0b1b3a',
                        emerald: '#064e3b',
                        crimson: '#3f0a0a',
                        sunset: '#3b1d0a',
                    };
                    if (upgrade && upgrade.backdropId) backdropColor = backdropMap[String(upgrade.backdropId)] || '';
                } catch {
                    backdropColor = '';
                }
            }
            return { id: String(gift.id), src, backdropColor };
            }).filter(Boolean);

        const count = pinnedItems.length;
        if (!count) return '';
        const positions = [
            [-115, -105], [-45, -112], [30, -112], [105, -105],
            [-145, -25], [145, -25], [-130, 55], [130, 55],
            [-68, -65], [68, -65],
        ];
        const orbits = pinnedItems.map((item, index) => {
            const position = positions[index % positions.length];
            const layer = Math.floor(index / positions.length);
            const scale = 0.46;
            const x = Math.round((position[0] + layer * 14) * scale);
            const y = Math.round((position[1] + layer * 14) * scale);
            const delay = -(index * 0.35).toFixed(2);
            const style = `--tg-pinned-x:${x}px;--tg-pinned-y:${y}px;animation-delay:${delay}s${item.backdropColor ? `;--tg-pinned-gift-bg:${escapeHtml(item.backdropColor)}` : ''}`;
            return `<button class="tg-pinned-gift-orbit" type="button" data-action="pinned-gift-open" data-gift-id="${escapeHtml(item.id)}" style="${style}"><img src="${escapeHtml(item.src)}" alt=""></button>`;
        }).join('');
        return `<span class="tg-pinned-gift-orbits">${orbits}</span>`;
    }

    function loadSetting(key, fallback) {
        return loadJson(key, fallback);
    }

    function applyAppearanceSettings() {
        const nightMode = !!loadSetting('tg_settings.nightMode', true);
        const theme = loadSetting('tg_settings.theme', nightMode ? 'dark' : 'light');
        document.body.setAttribute('data-theme', theme);

        const scale = Number(loadSetting('tg_settings.scale', 100));
        const bubbleRadius = Number(loadSetting('tg_settings.bubbleRadius', 16));
        const textSize = Number(loadSetting('tg_settings.textSize', 14));
        const fontFamily = loadSetting('tg_settings.fontFamily', 'Roboto');

        document.documentElement.style.fontSize = `${16 * (scale / 100)}px`;
        document.documentElement.style.setProperty('--tg-bubble-radius', `${bubbleRadius}px`);
        document.documentElement.style.setProperty('--tg-message-font-size', `${textSize}px`);
        document.documentElement.style.setProperty('--tg-font-family', fontFamily);
    }
    
    // Sample chat data
    const sampleChats = [
        { id: 1, name: 'John Doe', lastMessage: 'Hey, how are you?', time: '10:30 AM', unread: 0 },
        { id: 2, name: 'Tech Group', lastMessage: 'Alice: Check out this new framework!', time: '9:15 AM', unread: 0 },
        { id: 3, name: 'Mom', lastMessage: 'Call me when you can', time: 'Yesterday', unread: 0 },
        { id: 4, name: 'Work Team', lastMessage: 'Meeting at 3 PM', time: 'Yesterday', unread: 0 },
        { id: 5, name: 'Alex', lastMessage: 'Thanks for the help!', time: 'Monday', unread: 0 },
    ];

    const chatList = document.querySelector('.chat-list');
    const chatTitle = document.querySelector('.chat-title');
    const chatSubtitle = document.querySelector('.chat-subtitle');
    const chatBackButton = document.querySelector('.chat-back-btn');
    const chatSearchButton = document.querySelector('.chat-search-btn');
    const messagesContainer = document.querySelector('.messages');
    const messageInput = document.querySelector('.mi-field');
    const actionButton = document.querySelector('.mi-action');
    const emojiButton = document.querySelector('.mi-emoji');
    const attachButton = document.querySelector('.mi-attach');
    const emojiPanel = document.querySelector('.mi-emoji-panel');
    const attachInput = document.querySelector('.mi-file-folder');
    const searchInput = document.querySelector('.search-box input');
    const addContactButton = document.querySelector('.sidebar-action-add-contact');

    if (chatBackButton) {
        chatBackButton.addEventListener('click', () => setMobileChatOpen(false));
    }

    if (chatSearchButton) {
        chatSearchButton.addEventListener('click', () => {
            if (isMobileLayout()) setMobileChatOpen(false);
            if (searchInput) searchInput.focus();
        });
    }

    function openModal(html, opts) {
        closeModal();
        const options = opts || {};
        const overlay = document.createElement('div');
        overlay.className = 'tg-modal-overlay';
        if (options && options.overlayClass) {
            overlay.className = `${overlay.className} ${String(options.overlayClass)}`;
        }
        overlay.addEventListener('click', (e) => {
            if (e.target === overlay) closeModal();
        });
        overlay.innerHTML = `
            <div class="tg-modal${options && options.modalClass ? ` ${String(options.modalClass)}` : ''}" role="dialog" aria-modal="true">
                ${html}
            </div>
        `;
        document.body.appendChild(overlay);
    }

    function closeModal() {
        const existing = document.querySelector('.tg-modal-overlay');
        if (existing) existing.remove();
    }

    function normalizeEmailInput(value) {
        return (value || '').toString().trim().toLowerCase();
    }

    async function findUserByEmail(email) {
        const em = normalizeEmailInput(email);
        if (!em) return null;

        const apiBase = getApiBase();
        const token = getToken();
        if (apiBase && token) {
            try {
                const resp = await fetch(`${apiBase}/api/users/by-email?email=${encodeURIComponent(em)}`, {
                    headers: { Authorization: `Bearer ${token}` }
                });
                const data = await resp.json().catch(() => ({}));
                if (!resp.ok) return null;
                return data && data.user ? data.user : null;
            } catch {
                return null;
            }
        }

        try {
            const list = getLocalRegisteredUsers();
            const u = (list || []).find(x => normalizeEmailInput(x && x.email) === em);
            return u || null;
        } catch {
            return null;
        }
    }

    function setContactModalBusy(busy) {
        const overlay = document.querySelector('.tg-modal-overlay');
        if (!overlay) return;
        const ok = overlay.querySelector('[data-action="contact-ok"]');
        const firstNameInput = overlay.querySelector('[data-action="contact-first-name"]');
        const lastNameInput = overlay.querySelector('[data-action="contact-last-name"]');
        const emailInput = overlay.querySelector('[data-action="contact-email"]');
        if (ok) {
            const hasName = !!(firstNameInput && String(firstNameInput.value || '').trim());
            ok.disabled = !!busy || !hasName || !(emailInput && normalizeEmailInput(emailInput.value));
            ok.textContent = busy ? 'Поиск…' : 'OK';
        }
        if (firstNameInput) firstNameInput.disabled = !!busy;
        if (lastNameInput) lastNameInput.disabled = !!busy;
        if (emailInput) emailInput.disabled = !!busy;
    }

    function showNewMessageMenuModal() {
        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Новое сообщение</div>
                <button class="tg-modal-close" type="button" data-action="nm-close">×</button>
            </div>

            <div class="tg-modal-body">
                <input class="tg-modal-search" type="text" placeholder="Поиск">

                <div class="tg-newmsg-actions">
                    <button class="tg-newmsg-action" type="button" data-action="nm-create-group">
                        <span class="tg-newmsg-action-ic" aria-hidden="true"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8Z" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M23 21v-2a4 4 0 0 0-3-3.87" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M16 3.13a4 4 0 0 1 0 7.75" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></span>
                        <span class="tg-newmsg-action-text">Создать группу</span>
                    </button>
                    <button class="tg-newmsg-action" type="button" data-action="nm-new-contact">
                        <span class="tg-newmsg-action-ic" aria-hidden="true"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M20 21V19C20 16.7909 18.2091 15 16 15H8C5.79086 15 4 16.7909 4 19V21" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M12 11C14.2091 11 16 9.20914 16 7C16 4.79086 14.2091 3 12 3C9.79086 3 8 4.79086 8 7C8 9.20914 9.79086 11 12 11Z" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></span>
                        <span class="tg-newmsg-action-text">Новый контакт</span>
                    </button>
                    <button class="tg-newmsg-action" type="button" data-action="nm-create-channel">
                        <span class="tg-newmsg-action-ic" aria-hidden="true"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M3 11v2a2 2 0 0 0 2 2h2l5 4V5L7 9H5a2 2 0 0 0-2 2Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="M16 8a4 4 0 0 1 0 8" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M18.5 5.5a7 7 0 0 1 0 13" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></span>
                        <span class="tg-newmsg-action-text">Создать канал</span>
                    </button>
                </div>
            </div>
        `, { modalClass: 'tg-modal-newmsg' });

        const overlay = document.querySelector('.tg-modal-overlay');
        const searchEl = overlay ? overlay.querySelector('.tg-modal-search') : null;
        if (searchEl) searchEl.focus();
    }

    function showNewContactModal() {
        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Новый контакт</div>
                <button class="tg-modal-close" type="button" data-action="contact-close">×</button>
            </div>

            <div class="tg-modal-body">
                <div class="profile-field">
                    <div class="profile-field-label">Имя (обязательно)</div>
                    <input class="tg-input" type="text" autocomplete="given-name" data-action="contact-first-name" />
                </div>

                <div class="profile-field">
                    <div class="profile-field-label">Фамилия (необязательно)</div>
                    <input class="tg-input" type="text" autocomplete="family-name" data-action="contact-last-name" />
                </div>

                <div class="profile-field">
                    <div class="profile-field-label">Email</div>
                    <div class="tg-contact-email-row">
                        <input class="tg-input" type="email" inputmode="email" autocomplete="email" placeholder="" data-action="contact-email" />
                    </div>
                </div>
            </div>

            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="contact-cancel">Отмена</button>
                <button class="tg-pay-btn" type="button" data-action="contact-ok" disabled>OK</button>
            </div>
        `);

        const overlay = document.querySelector('.tg-modal-overlay');
        const firstNameInput = overlay ? overlay.querySelector('[data-action="contact-first-name"]') : null;
        if (firstNameInput) firstNameInput.focus();
    }

    let pendingCreateChat = null;

    function getDmPeersForPicker() {
        const chats = getChats();
        const peers = (chats || [])
            .filter(c => isDmChat(c))
            .map(c => ({
                id: String(c.peerId),
                name: c.name || 'User',
                avatarDataUrl: c.avatarDataUrl || null,
            }))
            .filter(p => p && p.id && String(p.id) !== String(currentUser.id));
        const seen = new Set();
        return peers.filter(p => {
            if (seen.has(p.id)) return false;
            seen.add(p.id);
            return true;
        });
    }

    function showPickMembersModal() {
        if (!pendingCreateChat || !pendingCreateChat.kind || !pendingCreateChat.name) return;
        const peers = getDmPeersForPicker();
        const rows = peers.length
            ? peers.map(p => {
                const avatar = p.avatarDataUrl
                    ? `<img src="${escapeHtml(p.avatarDataUrl)}" alt="avatar">`
                    : escapeHtml((p.name || '?').charAt(0).toUpperCase());
                return `
                    <button class="tg-member-row" type="button" data-action="member-toggle" data-peer-id="${escapeHtml(p.id)}">
                        <span class="tg-member-left">
                            <span class="tg-member-avatar">${avatar}</span>
                            <span class="tg-member-name">${escapeHtml(p.name || 'User')}</span>
                        </span>
                        <span class="tg-member-check" aria-hidden="true"><svg width="16" height="16" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M20 6 9 17l-5-5" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></span>
                    </button>
                `;
            }).join('')
            : `<div class="tg-modal-empty">Нет людей для добавления</div>`;

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title">Добавить участников</div>
                <button class="tg-modal-close" type="button" data-action="members-close">×</button>
            </div>

            <div class="tg-modal-body">
                <div class="tg-members-list">${rows}</div>
            </div>

            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="members-back">Назад</button>
                <button class="tg-pay-btn" type="button" data-action="members-create" disabled>Создать</button>
            </div>
        `, { modalClass: 'tg-modal-create' });

        const overlay = document.querySelector('.tg-modal-overlay');
        if (overlay) overlay.__selectedPeers = new Set();
    }

    function createNewChat(kind, name, members) {
        const title = (name || '').toString().trim();
        if (!title) return;

        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        const chats = getChats();
        const newChat = {
            id: Date.now(),
            kind,
            name: title,
            members: Array.isArray(members) ? members : [],
            lastMessage: kind === 'group' ? 'Group created' : 'Channel created',
            time,
            unread: 0
        };
        chats.unshift(newChat);
        setChats(chats);
        renderChats();
        openChat(newChat);
    }

    function showCreateGroupModal(initialName) {
        openModal(`
            <div class="tg-create-hero">
                <div class="tg-create-hero-ic" aria-hidden="true"><svg width="26" height="26" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8Z" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M23 21v-2a4 4 0 0 0-3-3.87" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M16 3.13a4 4 0 0 1 0 7.75" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></div>
                <div class="tg-create-hero-title">Создать группу</div>
            </div>

            <div class="tg-modal-body">
                <div class="profile-field">
                    <div class="profile-field-label">Введите имя группы</div>
                    <input class="tg-input" type="text" data-action="group-name" value="${escapeHtml(initialName || '')}" />
                </div>

                <div class="profile-field">
                    <div class="profile-field-label">Автоудаление сообщений</div>
                    <select class="tg-input" data-action="group-autodelete">
                        <option value="off">Откл.</option>
                    </select>
                </div>
            </div>

            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="group-cancel">Отмена</button>
                <button class="tg-pay-btn" type="button" data-action="group-ok" disabled>OK</button>
            </div>
        `, { modalClass: 'tg-modal-create' });

        const overlay = document.querySelector('.tg-modal-overlay');
        const nameInput = overlay ? overlay.querySelector('[data-action="group-name"]') : null;
        if (nameInput) {
            nameInput.focus();
            const ok = overlay.querySelector('[data-action="group-ok"]');
            if (ok) ok.disabled = !(String(nameInput.value || '').trim());
        }
    }

    function showCreateChannelModal(initialName, initialDesc) {
        openModal(`
            <div class="tg-create-hero">
                <div class="tg-create-hero-ic" aria-hidden="true"><svg width="26" height="26" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M3 11v2a2 2 0 0 0 2 2h2l5 4V5L7 9H5a2 2 0 0 0-2 2Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="M16 8a4 4 0 0 1 0 8" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M18.5 5.5a7 7 0 0 1 0 13" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></div>
                <div class="tg-create-hero-title">Создать канал</div>
            </div>

            <div class="tg-modal-body">
                <div class="profile-field">
                    <div class="profile-field-label">Имя канала</div>
                    <input class="tg-input" type="text" data-action="channel-name" value="${escapeHtml(initialName || '')}" />
                </div>

                <div class="profile-field">
                    <div class="profile-field-label">Описание</div>
                    <textarea class="tg-input tg-textarea" rows="3" data-action="channel-desc">${escapeHtml(initialDesc || '')}</textarea>
                    <div class="profile-hint">Можете указать дополнительное описание канала.</div>
                </div>
            </div>

            <div class="tg-modal-footer">
                <button class="tg-modal-cancel" type="button" data-action="channel-cancel">Отмена</button>
                <button class="tg-pay-btn" type="button" data-action="channel-ok" disabled>OK</button>
            </div>
        `, { modalClass: 'tg-modal-create' });

        const overlay = document.querySelector('.tg-modal-overlay');
        const nameInput = overlay ? overlay.querySelector('[data-action="channel-name"]') : null;
        if (nameInput) {
            nameInput.focus();
            const ok = overlay.querySelector('[data-action="channel-ok"]');
            if (ok) ok.disabled = !(String(nameInput.value || '').trim());
        }
    }

    function setActionMode(mode) {
        if (!actionButton) return;
        const next = mode === 'send' ? 'send' : 'mic';
        actionButton.setAttribute('data-mode', next);
        actionButton.setAttribute('aria-label', next === 'send' ? 'Send' : 'Voice message');
    }

    function updateActionMode() {
        if (!messageInput || !actionButton) return;
        if (messageInput.disabled) {
            setActionMode('mic');
            return;
        }
        const hasText = !!messageInput.value.trim();
        setActionMode(hasText ? 'send' : 'mic');
    }

    function insertAtCursor(input, text) {
        if (!input) return;
        const start = Number.isFinite(input.selectionStart) ? input.selectionStart : input.value.length;
        const end = Number.isFinite(input.selectionEnd) ? input.selectionEnd : input.value.length;
        const v = input.value || '';
        input.value = v.slice(0, start) + text + v.slice(end);
        const pos = start + text.length;
        if (typeof input.setSelectionRange === 'function') {
            input.setSelectionRange(pos, pos);
        }
        input.focus();
        updateActionMode();
    }

    function setEmojiPanelOpen(open) {
        if (!emojiPanel) return;
        emojiPanel.hidden = !open;
    }

    function toggleEmojiPanel() {
        if (!emojiPanel) return;
        setEmojiPanelOpen(!!emojiPanel.hidden);
    }

    function formatBytes(bytes) {
        const b = Math.max(0, Number(bytes) || 0);
        if (b < 1024) return `${b} B`;
        const kb = b / 1024;
        if (kb < 1024) return `${kb.toFixed(1)} KB`;
        const mb = kb / 1024;
        if (mb < 1024) return `${mb.toFixed(1)} MB`;
        const gb = mb / 1024;
        return `${gb.toFixed(1)} GB`;
    }

    function fileToDataUrl(file) {
        return new Promise((resolve) => {
            try {
                const reader = new FileReader();
                reader.onload = () => resolve(String(reader.result || ''));
                reader.onerror = () => resolve('');
                reader.readAsDataURL(file);
            } catch {
                resolve('');
            }
        });
    }

    function createAttachmentMessage(file, dataUrl) {
        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        const name = (file && file.name) ? String(file.name) : 'file';
        const size = file && typeof file.size === 'number' ? file.size : 0;
        const type = file && file.type ? String(file.type) : '';
        const relPath = (file && file.webkitRelativePath) ? String(file.webkitRelativePath) : '';
        const isImage = type.startsWith('image/');
        return {
            id: `m-${Date.now()}-${Math.random().toString(16).slice(2)}`,
            sender: 'me',
            createdAt: now.toISOString(),
            time,
            status: 'sent',
            kind: isImage ? 'image' : 'file',
            text: '',
            file: {
                name,
                size,
                type,
                relPath,
                dataUrl: dataUrl || ''
            }
        };
    }

    function createVoiceMessage(dataUrl, durationMs) {
        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        return {
            id: `m-${Date.now()}-${Math.random().toString(16).slice(2)}`,
            sender: 'me',
            createdAt: now.toISOString(),
            time,
            status: 'sent',
            kind: 'audio',
            text: '',
            audio: {
                dataUrl: dataUrl || '',
                durationMs: Math.max(0, Number(durationMs) || 0)
            }
        };
    }

    let mediaRecorder = null;
    let recordChunks = [];
    let recordStartTs = 0;

    async function startVoiceRecording() {
        if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
            if (window.UI && typeof window.UI.notifyKey === 'function') window.UI.notifyKey('voice_not_supported', 'error');
            else if (window.UI && typeof window.UI.toast === 'function') window.UI.toast('Voice recording is not supported in this browser.', { type: 'error' });
            else {
                try {
                    let root = document.querySelector('.fx-toast-root');
                    if (!root) {
                        root = document.createElement('div');
                        root.className = 'fx-toast-root';
                        document.body.appendChild(root);
                    }
                    const el = document.createElement('div');
                    el.className = 'fx-toast fx-toast-error';
                    el.textContent = 'Voice recording is not supported in this browser.';
                    root.appendChild(el);
                    setTimeout(() => {
                        el.classList.add('is-leaving');
                        setTimeout(() => {
                            try { el.remove(); } catch { }
                        }, 180);
                    }, 2600);
                } catch {
                    // ignore
                }
            }
            return;
        }
        const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
        recordChunks = [];
        recordStartTs = Date.now();
        mediaRecorder = new MediaRecorder(stream);
        mediaRecorder.ondataavailable = (e) => {
            if (e.data && e.data.size > 0) recordChunks.push(e.data);
        };
        mediaRecorder.onstop = async () => {
            try {
                const durationMs = Date.now() - recordStartTs;
                const mime = (mediaRecorder && mediaRecorder.mimeType) ? mediaRecorder.mimeType : 'audio/webm';
                const blob = new Blob(recordChunks, { type: mime });
                const dataUrl = await fileToDataUrl(new File([blob], 'voice.webm', { type: mime }));

                stream.getTracks().forEach(t => t.stop());
                mediaRecorder = null;
                recordChunks = [];

                if (!activeChatId) return;
                const messages = getMessages(activeChatId);
                messages.push(createVoiceMessage(dataUrl, durationMs));
                setMessages(activeChatId, messages);
                updateChatPreview(activeChatId, 'Voice message');
                const chats = getChats();
                const chat = chats.find(c => c.id === activeChatId);
                if (chat) {
                    renderMessages(chat);
                    renderChats();
                }
            } catch {
                try {
                    stream.getTracks().forEach(t => t.stop());
                } catch {}
                mediaRecorder = null;
                recordChunks = [];
            } finally {
                if (actionButton) actionButton.classList.remove('is-recording');
                updateActionMode();
            }
        };
        if (actionButton) actionButton.classList.add('is-recording');
        mediaRecorder.start();
    }

    function stopVoiceRecording() {
        if (!mediaRecorder) return;
        try {
            mediaRecorder.stop();
        } catch {
            return;
        }
    }

    function isMobileLayout() {
        return window.matchMedia('(max-width: 768px)').matches;
    }

    function setMobileChatOpen(open) {
        if (!isMobileLayout()) return;
        document.body.classList.toggle('is-mobile-chat-open', !!open);
    }
    
    // Sample data for search
    const allUsers = [
        { id: 101, name: 'Alice Johnson', type: 'user', status: 'online' },
        { id: 102, name: 'Bob Smith', type: 'user', status: 'offline' },
        { id: 103, name: 'Tech Channel', type: 'channel', subscribers: '15.2K' },
        { id: 104, name: 'News Updates', type: 'channel', subscribers: '8.7K' },
        { id: 105, name: 'Development Team', type: 'group', members: 12 },
        { id: 106, name: 'Family Chat', type: 'group', members: 5 },
    ];
    
    let isSearchMode = false;
    let searchResults = [];
    let searchDebounceTimer = null;

    const chatsStorageKey = `telegramChats:${currentUser.id}`;
    function getChats() {
        const chats = loadJson(chatsStorageKey, sampleChats);
        return (chats || []).map(c => ({ ...c, unread: 0 }));
    }

    function setChats(nextChats) {
        saveJson(chatsStorageKey, nextChats);
    }

    function getDmChatId(peerId) {
        return `dm-${String(peerId || '').trim()}`;
    }

    function isDmChat(chat) {
        return !!(chat && chat.kind === 'dm' && chat.peerId);
    }

    function upsertChat(chat) {
        if (!chat || !chat.id) return;
        const chats = getChats();
        const idx = chats.findIndex(c => String(c.id) === String(chat.id));
        const next = {
            ...chat,
            unread: 0,
        };
        if (idx === -1) {
            chats.unshift(next);
        } else {
            chats[idx] = { ...chats[idx], ...next, unread: 0 };
        }
        setChats(chats);
    }

    async function syncThreadsFromServerBestEffort() {
        try {
            const apiBase = getApiBase();
            const token = getToken();
            if (!apiBase || !token) return;
            const resp = await fetch(`${apiBase}/api/messages/threads`, {
                headers: { Authorization: `Bearer ${token}` }
            });
            const data = await resp.json().catch(() => ({}));
            if (!resp.ok) return;
            const threads = Array.isArray(data.threads) ? data.threads : [];
            for (const t of threads) {
                const peer = t && t.peer ? t.peer : null;
                if (!peer || !peer.id) continue;
                if (String(peer.id) === String(currentUser.id)) continue;
                const ts = Number(t.ts || 0);
                const time = ts ? new Date(ts).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : '';
                upsertChat({
                    id: getDmChatId(peer.id),
                    kind: 'dm',
                    peerId: String(peer.id),
                    name: peer.name || peer.username || 'User',
                    avatarDataUrl: peer.avatarDataUrl || null,
                    lastMessage: (t.lastMessage || '').toString() || 'Start a conversation',
                    time,
                });
            }
        } catch {
            return;
        }
    }

    async function syncDmMessagesFromServerBestEffort(peerId) {
        try {
            const apiBase = getApiBase();
            const token = getToken();
            if (!apiBase || !token) return;
            const pid = String(peerId || '').trim();
            if (!pid) return;
            const resp = await fetch(`${apiBase}/api/messages/dm/${encodeURIComponent(pid)}`, {
                headers: { Authorization: `Bearer ${token}` }
            });
            const data = await resp.json().catch(() => ({}));
            if (!resp.ok) return;
            const list = Array.isArray(data.messages) ? data.messages : [];
            const chatId = getDmChatId(pid);
            const mapped = list.map(m => {
                const ts = Number(m.ts || 0);
                const when = ts ? new Date(ts) : null;
                return {
                    id: m.id || `m-${ts}-${Math.random().toString(16).slice(2)}`,
                    text: (m.text || '').toString(),
                    sender: String(m.fromUserId) === String(currentUser.id) ? 'me' : 'peer',
                    createdAt: when ? when.toISOString() : new Date().toISOString(),
                    time: when ? when.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : '',
                    status: String(m.fromUserId) === String(currentUser.id) ? 'read' : '',
                };
            });
            setMessages(chatId, mapped);

            const last = mapped.length ? mapped[mapped.length - 1] : null;
            if (last) {
                upsertChat({
                    id: chatId,
                    kind: 'dm',
                    peerId: pid,
                    name: (data.peer && (data.peer.name || data.peer.username)) ? (data.peer.name || data.peer.username) : 'User',
                    avatarDataUrl: (data.peer && data.peer.avatarDataUrl) ? data.peer.avatarDataUrl : null,
                    lastMessage: last.text || 'Start a conversation',
                    time: last.time || '',
                });
            }
        } catch {
            return;
        }
    }

    function getMessagesKey(chatId) {
        return `telegramMessages:${currentUser.id}:${chatId}`;
    }

    function getMessages(chatId) {
        return loadJson(getMessagesKey(chatId), []);
    }

    function setMessages(chatId, messages) {
        saveJson(getMessagesKey(chatId), messages);
    }

    let activeChatId = null;
    
    // Add the settings menu button to the sidebar
    function addUserProfile() {
        const sidebarHeader = document.querySelector('.sidebar-header');
        const settingsButton = document.createElement('button');
        settingsButton.className = 'sidebar-settings-menu-btn';
        settingsButton.type = 'button';
        settingsButton.setAttribute('aria-label', 'Settings');
        settingsButton.title = 'Settings';
        settingsButton.innerHTML = `
            <svg width="22" height="22" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
                <path d="M4 6H20M4 12H20M4 18H20" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>
            </svg>
        `;
        settingsButton.addEventListener('click', openSettings);
        sidebarHeader.insertBefore(settingsButton, sidebarHeader.firstChild);
    }

    function openSettings() {
        window.location.href = 'settings.html';
    }

    function openPinnedGiftModal(giftId) {
        const gifts = loadJson(`tg_gifts:${currentUser.id}`, []);
        const gift = Array.isArray(gifts)
            ? gifts.find(item => String(item.id) === String(giftId))
            : null;
        if (!gift) return;

        const pinned = loadJson(`tg_pinned_gifts:${currentUser.id}`, []);
        const pinnedEntry = Array.isArray(pinned)
            ? pinned.find(item => item && String(item.id) === String(giftId))
            : null;
        const profileNft = getProfileNftForUser(currentUser);
        const profileNftSelected = profileNft && profileNft.id === String(giftId) ? profileNft : null;

        let src = (profileNftSelected && profileNftSelected.src
            ? profileNftSelected.src
            : pinnedEntry && pinnedEntry.imageSrc ? pinnedEntry.imageSrc : gift.imageSrc || '').toString().trim();
        if (!src && gift.giftId) src = `assets/gifts/${String(gift.giftId)}.png`;

        let backdropColor = profileNftSelected && profileNftSelected.backdropColor
            ? String(profileNftSelected.backdropColor)
            : pinnedEntry && pinnedEntry.backdropColor ? String(pinnedEntry.backdropColor) : '';
        const title = gift.title || gift.name || (gift.giftId ? String(gift.giftId).replace(/^(gift_|limited_)/, '').replace(/_/g, ' ') : 'Подарок');
        const price = Number(gift.price) || 0;

        openModal(`
            <div class="tg-modal-header">
                <div class="tg-modal-title"></div>
                <button class="tg-modal-close" type="button" data-action="pinned-gift-close">×</button>
            </div>
            <div class="tg-gift-view">
                <div class="tg-gift-view-emoji"${backdropColor ? ` style="background-color:${escapeHtml(backdropColor)}"` : ''}>
                    ${src ? `<img class="tg-gift-view-emoji-media" src="${escapeHtml(src)}" alt="gift">` : escapeHtml(gift.emoji || '🎁')}
                </div>
                <div class="tg-gift-view-title">${escapeHtml(title)}</div>
                <div class="tg-gift-view-subtitle">Подарок в вашем профиле стоимостью ${escapeHtml(String(price))} звёзд.</div>
                <div class="tg-gift-view-footer">
                    <button class="tg-gift-view-ok" type="button" data-action="pinned-gift-close">OK</button>
                </div>
            </div>
        `);
    }

    function normalizeQuery(value) {
        return (value || '').toString().trim().toLowerCase();
    }

    function getLocalRegisteredUsers() {
        try {
            const raw = localStorage.getItem('telegramUsers');
            const users = JSON.parse(raw || '[]');
            return Array.isArray(users) ? users : [];
        } catch {
            return [];
        }
    }

    function searchLocalRegisteredUsers(query) {
        const qRaw = (query || '').toString().trim();
        const q = normalizeQuery(qRaw);
        if (!q) return [];

        const needle = q.replace(/^@/, '');
        const list = getLocalRegisteredUsers();
        return list
            .filter(u => u && u.id && String(u.id) !== String(currentUser.id))
            .filter(u => {
                const name = normalizeQuery(u && u.name);
                const username = normalizeQuery(u && u.username);
                return (username && username.includes(needle)) || (name && name.includes(needle));
            })
            .slice(0, 20)
            .map(u => ({
                id: `dir-local-${u.id}`,
                name: u.name || u.username || 'User',
                type: 'user',
                status: u.username ? `@${u.username}` : '',
                user: u,
            }));
    }

    async function searchDirectoryRemote(query) {
        const q = (query || '').toString().trim();
        const apiBase = getApiBase();
        const token = getToken();
        if (!apiBase || !token || !q) return [];
        try {
            const resp = await fetch(`${apiBase}/api/users/search?q=${encodeURIComponent(q)}`, {
                headers: { Authorization: `Bearer ${token}` }
            });
            const data = await resp.json().catch(() => ({}));
            if (!resp.ok) return [];
            const users = Array.isArray(data.users) ? data.users : [];
            const mapped = users
                .filter(u => u && u.id && String(u.id) !== String(currentUser.id))
                .map(u => ({
                id: `dir-${u.id}`,
                name: u.name || u.username || 'User',
                type: 'user',
                status: u.username ? `@${u.username}` : '',
                user: u,
            }));
            if (mapped.length) return mapped;

            const maybeUsername = q.replace(/^@/, '').trim();
            if (!maybeUsername || maybeUsername.includes(' ')) return [];
            const resp2 = await fetch(`${apiBase}/api/users/${encodeURIComponent(maybeUsername)}`, {
                headers: { Authorization: `Bearer ${token}` }
            });
            const data2 = await resp2.json().catch(() => ({}));
            if (!resp2.ok) return [];
            const u = data2 && data2.user ? data2.user : null;
            if (!u || !u.id || String(u.id) === String(currentUser.id)) return [];
            return [{
                id: `dir-${u.id}`,
                name: u.name || u.username || 'User',
                type: 'user',
                status: u.username ? `@${u.username}` : '',
                user: u,
            }];
        } catch {
            return [];
        }
    }

    async function filterSearchResults(query) {
        const q = normalizeQuery(query);
        if (!q) return [];

        const chats = getChats();
        const chatMatches = chats
            .filter(chat => normalizeQuery(chat.name).includes(q))
            .map(chat => ({
                id: `chat-${chat.id}`,
                name: chat.name,
                type: 'chat',
                chat
            }));

        let directoryMatches = [];
        if (getApiBase()) {
            directoryMatches = await searchDirectoryRemote(query);
            if (!directoryMatches.length) {
                directoryMatches = searchLocalRegisteredUsers(query);
            }
        } else {
            const localReg = searchLocalRegisteredUsers(query);
            directoryMatches = localReg.length
                ? localReg
                : allUsers
                    .filter(item => normalizeQuery(item.name).includes(q))
                    .map(item => ({
                        ...item,
                        id: `dir-${item.id}`
                    }));
        }

        const merged = [...chatMatches, ...directoryMatches];
        const seen = new Set();
        return merged.filter(item => {
            const key = `${item.type}:${normalizeQuery(item.name)}`;
            if (seen.has(key)) return false;
            seen.add(key);
            return true;
        });
    }

    function renderEmptySearch(query) {
        const q = (query || '').trim();
        chatList.innerHTML = '';

        const empty = document.createElement('div');
        empty.className = 'search-empty';
        empty.textContent = q ? `No results for "${q}"` : 'Type to search';
        chatList.appendChild(empty);
    }

    function renderSearchResults(query, results) {
        chatList.innerHTML = '';

        if (!query || !query.trim()) {
            renderChats();
            return;
        }

        if (!results.length) {
            renderEmptySearch(query);
            return;
        }

        results.forEach(item => {
            const resultElement = document.createElement('div');
            resultElement.className = 'chat-item';

            const badge = item.type === 'chat' ? 'Chat' : item.type;
            resultElement.innerHTML = `
                <div class="chat-avatar">${escapeHtml(item.name.charAt(0).toUpperCase())}</div>
                <div class="chat-content">
                    <div class="chat-name">${escapeHtml(item.name)}</div>
                    <div class="chat-last-message"><span class="search-badge">${badge}</span></div>
                </div>
            `;

            resultElement.addEventListener('click', () => openFromSearchResult(item));
            chatList.appendChild(resultElement);
        });
    }

    function openFromSearchResult(item) {
        if (item.type === 'chat' && item.chat) {
            openChat(item.chat);
            return;
        }

        createOrOpenDirectoryItem(item);
    }

    function createOrOpenDirectoryItem(item) {
        if (item && item.type === 'user' && item.user && item.user.id) {
            const peer = item.user;
            const chatId = getDmChatId(peer.id);
            const chats = getChats();
            const existing = chats.find(c => String(c.id) === String(chatId));
            if (existing) {
                openChat(existing);
                return;
            }

            const now = new Date();
            const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
            const newChat = {
                id: chatId,
                kind: 'dm',
                peerId: String(peer.id),
                name: peer.name || peer.username || 'User',
                avatarDataUrl: peer.avatarDataUrl || null,
                lastMessage: 'Start a conversation',
                time,
                unread: 0
            };
            chats.unshift(newChat);
            setChats(chats);
            renderChats();
            openChat(newChat);
            return;
        }

        const name = item.name;
        const chats = getChats();
        const existing = chats.find(c => normalizeQuery(c.name) === normalizeQuery(name));
        if (existing) {
            openChat(existing);
            return;
        }

        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        const newChat = {
            id: Date.now(),
            name,
            lastMessage: item.type === 'user' ? 'Start a conversation' : 'Tap to open',
            time,
            unread: 0
        };
        chats.unshift(newChat);
        setChats(chats);
        renderChats();
        openChat(newChat);
    }

    function setSearchMode(enabled) {
        isSearchMode = enabled;
        if (!isSearchMode) {
            searchResults = [];
            renderChats();
        }
    }

    let lastSearchSeq = 0;
    async function handleSearchInput() {
        const query = searchInput.value;
        const q = normalizeQuery(query);
        const seq = ++lastSearchSeq;

        if (!q) {
            setSearchMode(false);
            return;
        }

        isSearchMode = true;
        const results = await filterSearchResults(query);
        if (seq !== lastSearchSeq) return;
        searchResults = results;
        renderSearchResults(query, searchResults);
    }

    // Render chat list
    function renderChats() {
        chatList.innerHTML = '';
        const chats = getChats();
        chats.forEach(chat => {
            const chatElement = document.createElement('div');
            chatElement.className = 'chat-item';
            const safeName = (chat && chat.name ? String(chat.name) : '');
            const avatarHtml = chat && chat.avatarDataUrl
                ? `<img class="chat-avatar-img" src="${escapeHtml(chat.avatarDataUrl)}" alt="avatar">`
                : escapeHtml((safeName || '?').charAt(0).toUpperCase());
            chatElement.innerHTML = `
                <div class="chat-avatar">${avatarHtml}</div>
                <div class="chat-content">
                    <div class="chat-name">${escapeHtml(safeName)}</div>
                    <div class="chat-last-message">${chat.lastMessage}</div>
                </div>
                <div class="chat-meta">
                    <div class="chat-time">${chat.time}</div>
                    ${chat.unread > 0 ? `<div class="unread-count">${chat.unread}</div>` : ''}
                </div>
            `;
            chatElement.addEventListener('click', () => openChat(chat));
            chatList.appendChild(chatElement);
        });
    }

    function statusToTicks(status) {
        const one = '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true"><path d="M20 6 9 17l-5-5" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>';
        if (status === 'read') return `${one}${one}`;
        if (status === 'delivered') return `${one}${one}`;
        if (status === 'sent') return `${one}`;
        return '';
    }

    function renderMessages(chat) {
        const messages = getMessages(chat.id);
        messagesContainer.innerHTML = '';
        if (chatTitle) chatTitle.textContent = chat.name || 'Chat';
        const status = typeof chat.statusText === 'string'
            ? chat.statusText
            : typeof chat.lastSeen === 'string'
                ? chat.lastSeen
                : chat.status === 'online'
                    ? 'в сети'
                    : chat.status === 'offline'
                        ? 'был(а) недавно'
                        : '';
        if (chatSubtitle) chatSubtitle.textContent = status;

        const list = document.createElement('div');
        list.className = 'message-list';
        messagesContainer.appendChild(list);

        if (!messages.length) {
            const welcome = document.createElement('div');
            welcome.className = 'welcome-message';
            welcome.innerHTML = `<p>This is the beginning of your conversation with ${chat.name}</p>`;
            list.appendChild(welcome);
        }

        messages.forEach((m) => {
            const el = document.createElement('div');
            el.className = `message ${m.sender === 'me' ? 'sent' : 'received'}`;
            const safeText = escapeHtml(m.text || '');
            let bodyHtml = `<div class="message-text">${safeText}</div>`;

            const isMe = m.sender === 'me';
            const senderName = isMe
                ? (currentUser && currentUser.name ? String(currentUser.name) : 'Me')
                : (chat && chat.name ? String(chat.name) : 'User');
            const senderAvatar = isMe
                ? (currentUser && currentUser.avatarDataUrl ? String(currentUser.avatarDataUrl) : '')
                : (chat && chat.avatarDataUrl ? String(chat.avatarDataUrl) : '');

            const avatarInner = senderAvatar
                ? `<img class="message-sender-avatar-img" src="${escapeHtml(senderAvatar)}" alt="avatar">`
                : `<span class="message-sender-avatar-letter">${escapeHtml((senderName || '?').charAt(0).toUpperCase())}</span>`;
            const senderHtml = isDmChat(chat) ? '' : `
                <div class="message-sender">
                    <span class="message-sender-avatar">${avatarInner}</span>
                    <span class="message-sender-name">${escapeHtml(senderName)}</span>
                </div>
            `;

            if (m && m.kind === 'image' && m.file && m.file.dataUrl) {
                const alt = escapeHtml(m.file.name || 'image');
                const src = escapeHtml(m.file.dataUrl);
                bodyHtml = `
                    <div class="message-text">
                        <img class="message-image" src="${src}" alt="${alt}">
                    </div>
                `;
            } else if (m && m.kind === 'file' && m.file) {
                const name = escapeHtml(m.file.relPath || m.file.name || 'file');
                const size = escapeHtml(formatBytes(m.file.size || 0));
                if (m.file.dataUrl) {
                    const href = escapeHtml(m.file.dataUrl);
                    bodyHtml = `
                        <div class="message-text">
                            <a class="message-file" href="${href}" download="${escapeHtml(m.file.name || 'file')}">${name}</a>
                            <div class="message-meta"><span class="message-time">${size}</span></div>
                        </div>
                    `;
                } else {
                    bodyHtml = `
                        <div class="message-text">${escapeHtml(name)} <span class="message-time">(${size})</span></div>
                    `;
                }
            } else if (m && m.kind === 'audio' && m.audio && m.audio.dataUrl) {
                const src = escapeHtml(m.audio.dataUrl);
                bodyHtml = `
                    <div class="message-text">
                        <audio class="message-audio" controls src="${src}"></audio>
                    </div>
                `;
            }

            el.innerHTML = `
                ${senderHtml}
                ${bodyHtml}
                <div class="message-meta">
                    <span class="message-time">${m.time || ''}</span>
                    ${m.sender === 'me' ? `<span class="message-status ${m.status || 'sent'}">${statusToTicks(m.status)}</span>` : ''}
                </div>
            `;
            list.appendChild(el);
        });

        messagesContainer.scrollTop = messagesContainer.scrollHeight;
    }

    function updateMessageStatus(chatId, messageId, status) {
        const messages = getMessages(chatId);
        const idx = messages.findIndex(m => m.id === messageId);
        if (idx === -1) return;
        messages[idx].status = status;
        setMessages(chatId, messages);
    }

    function updateChatPreview(chatId, lastMessageText) {
        const chats = getChats();
        const idx = chats.findIndex(c => c.id === chatId);
        if (idx === -1) return;

        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        chats[idx] = {
            ...chats[idx],
            lastMessage: lastMessageText,
            time
        };
        setChats(chats);
    }

    // Open chat
    async function openChat(chat) {
        activeChatId = chat.id;
        chatTitle.textContent = chat.name;

        setMobileChatOpen(true);

        const chats = getChats();
        const idx = chats.findIndex(c => c.id === chat.id);
        if (idx !== -1 && chats[idx].unread !== 0) {
            chats[idx] = { ...chats[idx], unread: 0 };
            setChats(chats);
            renderChats();
        }

        if (isDmChat(chat) && getApiBase()) {
            await syncDmMessagesFromServerBestEffort(chat.peerId);
        }
        renderMessages(chat);
        messageInput.disabled = false;
        if (attachButton) attachButton.disabled = false;
        if (emojiButton) emojiButton.disabled = false;
        if (actionButton) actionButton.disabled = false;
        updateActionMode();
    }

    // Send message
    function sendMessage() {
        const message = messageInput.value.trim();
        if (!message) return;
        if (!activeChatId) return;

        const chats = getChats();
        const activeChat = chats.find(c => String(c.id) === String(activeChatId)) || null;

        if (activeChat && isDmChat(activeChat) && getApiBase()) {
            const now = new Date();
            const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
            const localMsg = {
                id: `local-${Date.now()}-${Math.random().toString(16).slice(2)}`,
                text: message,
                sender: 'me',
                createdAt: now.toISOString(),
                time,
                status: 'sent'
            };

            const existingMsgs = getMessages(activeChatId);
            existingMsgs.push(localMsg);
            setMessages(activeChatId, existingMsgs);
            updateChatPreview(activeChatId, message);

            const chat = chats.find(c => String(c.id) === String(activeChatId));
            if (chat) {
                renderMessages(chat);
                renderChats();
            }

            messageInput.value = '';
            updateActionMode();

            (async () => {
                try {
                    const apiBase = getApiBase();
                    const token = getToken();
                    if (!apiBase || !token) return;
                    const resp = await fetch(`${apiBase}/api/messages/dm/${encodeURIComponent(activeChat.peerId)}`, {
                        method: 'POST',
                        headers: {
                            'Content-Type': 'application/json',
                            Authorization: `Bearer ${token}`
                        },
                        body: JSON.stringify({ text: message })
                    });
                    if (!resp.ok) return;
                    await syncDmMessagesFromServerBestEffort(activeChat.peerId);
                    updateChatPreview(activeChatId, message);
                    renderChats();

                    const chats2 = getChats();
                    const chat2 = chats2.find(c => String(c.id) === String(activeChatId));
                    if (chat2 && String(activeChatId) === String(chat2.id)) {
                        renderMessages(chat2);
                    }
                } catch {
                    return;
                }
            })();

            return;
        }

        const now = new Date();
        const time = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        const msg = {
            id: `m-${Date.now()}`,
            text: message,
            sender: 'me',
            createdAt: now.toISOString(),
            time,
            status: 'sent'
        };

        const messages = getMessages(activeChatId);
        messages.push(msg);
        setMessages(activeChatId, messages);
        updateChatPreview(activeChatId, message);

        const chat = chats.find(c => String(c.id) === String(activeChatId));
        if (chat) {
            renderMessages(chat);
            renderChats();
        }

        if (activeChat && isDmChat(activeChat) && !getApiBase()) {
            try {
                const peerId = String(activeChat.peerId || '').trim();
                if (peerId) {
                    const peerChatsKey = `telegramChats:${peerId}`;
                    const peerChatId = getDmChatId(currentUser.id);
                    const peerChats = loadJson(peerChatsKey, []);
                    const pidx = (peerChats || []).findIndex(c => String(c.id) === String(peerChatId));
                    const now2 = new Date();
                    const time2 = now2.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
                    const peerChatObj = {
                        id: peerChatId,
                        kind: 'dm',
                        peerId: String(currentUser.id),
                        name: currentUser.name || currentUser.username || 'User',
                        lastMessage: message,
                        time: time2,
                        unread: 0,
                    };
                    if (pidx === -1) peerChats.unshift(peerChatObj);
                    else peerChats[pidx] = { ...peerChats[pidx], ...peerChatObj };
                    saveJson(peerChatsKey, peerChats);

                    const peerMessagesKey = `telegramMessages:${peerId}:${peerChatId}`;
                    const peerMsgs = loadJson(peerMessagesKey, []);
                    peerMsgs.push({
                        id: `m-${Date.now()}`,
                        text: message,
                        sender: 'peer',
                        createdAt: now2.toISOString(),
                        time: time2,
                        status: ''
                    });
                    saveJson(peerMessagesKey, peerMsgs);
                }
            } catch {
                // ignore
            }
        }

        messageInput.value = '';
        updateActionMode();

        setTimeout(() => {
            updateMessageStatus(activeChatId, msg.id, 'delivered');
            const chats2 = getChats();
            const chat2 = chats2.find(c => c.id === activeChatId);
            if (chat2) renderMessages(chat2);
        }, 500);

        setTimeout(() => {
            updateMessageStatus(activeChatId, msg.id, 'read');
            const chats2 = getChats();
            const chat2 = chats2.find(c => c.id === activeChatId);
            if (chat2) renderMessages(chat2);
        }, 1500);
    }

    // Event listeners
    if (actionButton) {
        actionButton.addEventListener('click', async () => {
            const mode = String(actionButton.getAttribute('data-mode'));
            if (mode === 'send') {
                sendMessage();
                return;
            }
            if (!activeChatId) return;
            if (mediaRecorder) {
                stopVoiceRecording();
                return;
            }
            try {
                await startVoiceRecording();
            } catch {
                if (actionButton) actionButton.classList.remove('is-recording');
                if (window.UI && typeof window.UI.notifyKey === 'function') window.UI.notifyKey('mic_permission_denied', 'error');
            }
        });
    }

    messageInput.addEventListener('keydown', (e) => {
        if (e.key === 'Enter' && !e.shiftKey) {
            e.preventDefault();
            sendMessage();
        }
        if (e.key === 'Escape') {
            setEmojiPanelOpen(false);
        }
    });

    messageInput.addEventListener('input', () => {
        updateActionMode();
    });

    if (emojiButton) {
        emojiButton.addEventListener('click', (e) => {
            e.stopPropagation();
            if (messageInput.disabled) return;
            toggleEmojiPanel();
        });
    }

    if (emojiPanel) {
        emojiPanel.addEventListener('click', (e) => {
            const btn = e.target && e.target.closest ? e.target.closest('.mi-emoji-item') : null;
            if (!btn) return;
            const emoji = btn.getAttribute('data-emoji') || '';
            if (!emoji) return;
            insertAtCursor(messageInput, emoji);
            setEmojiPanelOpen(false);
        });
    }

    if (attachButton && attachInput) {
        attachButton.addEventListener('click', () => {
            if (attachButton.disabled) return;
            if (!activeChatId) return;
            attachInput.click();
        });

        attachInput.addEventListener('change', async () => {
            try {
                if (!activeChatId) return;
                const files = Array.from(attachInput.files || []);
                if (!files.length) return;

                const messages = getMessages(activeChatId);
                for (const f of files.slice(0, 25)) {
                    const shouldRead = true;
                    const dataUrl = shouldRead ? await fileToDataUrl(f) : '';
                    messages.push(createAttachmentMessage(f, dataUrl));
                }

                setMessages(activeChatId, messages);
                const last = files.length === 1
                    ? `${files[0].name}`
                    : `${files.length} files`;
                updateChatPreview(activeChatId, last);

                const chats = getChats();
                const chat = chats.find(c => c.id === activeChatId);
                if (chat) {
                    renderMessages(chat);
                    renderChats();
                }
            } finally {
                attachInput.value = '';
            }
        });
    }

    document.addEventListener('click', (e) => {
        if (!emojiPanel || emojiPanel.hidden) return;
        const t = e.target;
        if (emojiPanel.contains(t)) return;
        if (emojiButton && emojiButton.contains(t)) return;
        setEmojiPanelOpen(false);
    });

    searchInput.addEventListener('input', () => {
        if (searchDebounceTimer) {
            clearTimeout(searchDebounceTimer);
        }
        searchDebounceTimer = setTimeout(handleSearchInput, 150);
    });

    searchInput.addEventListener('keydown', (e) => {
        if (e.key === 'Escape') {
            searchInput.value = '';
            setSearchMode(false);
            searchInput.blur();
        }
    });

    if (addContactButton) {
        addContactButton.addEventListener('click', () => {
            showNewMessageMenuModal();
        });
    }

    document.addEventListener('keydown', (e) => {
        const overlay = document.querySelector('.tg-modal-overlay');
        if (!overlay) return;
        if (e.key === 'Escape') {
            closeModal();
            return;
        }
        if (e.key !== 'Enter') return;

        const contactOk = overlay.querySelector('[data-action="contact-ok"]');
        if (contactOk) {
            const firstNameInput = overlay.querySelector('[data-action="contact-first-name"]');
            const lastNameInput = overlay.querySelector('[data-action="contact-last-name"]');
            const emailInput = overlay.querySelector('[data-action="contact-email"]');
            if (
                (firstNameInput && document.activeElement === firstNameInput) ||
                (lastNameInput && document.activeElement === lastNameInput) ||
                (emailInput && document.activeElement === emailInput)
            ) {
                if (!contactOk.disabled) contactOk.click();
            }
        }

        const groupInput = overlay.querySelector('[data-action="group-name"]');
        if (groupInput && document.activeElement === groupInput) {
            const ok = overlay.querySelector('[data-action="group-ok"]');
            if (ok && !ok.disabled) ok.click();
        }

        const channelInput = overlay.querySelector('[data-action="channel-name"]');
        if (channelInput && document.activeElement === channelInput) {
            const ok = overlay.querySelector('[data-action="channel-ok"]');
            if (ok && !ok.disabled) ok.click();
        }

        const createBtn = overlay.querySelector('[data-action="members-create"]');
        if (createBtn && !createBtn.disabled) {
            if (document.activeElement && (document.activeElement.getAttribute('data-action') || '') === 'member-toggle') {
                return;
            }
            createBtn.click();
        }
    });

    document.addEventListener('click', (e) => {
        const btn = e.target && e.target.closest ? e.target.closest('[data-action]') : null;
        if (!btn) return;
        const action = btn.getAttribute('data-action') || '';

        if (action === 'pinned-gift-close') {
            closeModal();
            return;
        }

        if (action === 'pinned-gift-open') {
            openPinnedGiftModal(btn.getAttribute('data-gift-id'));
            return;
        }

        if (action === 'profile-nft-open') {
            openPinnedGiftModal(btn.getAttribute('data-gift-id'));
        }
    });

    document.addEventListener('input', (e) => {
        const overlay = document.querySelector('.tg-modal-overlay');
        if (!overlay) return;
        const el = e.target;
        if (!el || !(el.getAttribute && el.getAttribute('data-action'))) return;
        const a = el.getAttribute('data-action');

        if (a === 'contact-email' || a === 'contact-first-name' || a === 'contact-last-name') {
            setContactModalBusy(false);
        }

        if (a === 'group-name') {
            const ok = overlay.querySelector('[data-action="group-ok"]');
            if (!ok) return;
            ok.disabled = !(String(el.value || '').trim());
        }

        if (a === 'channel-name') {
            const ok = overlay.querySelector('[data-action="channel-ok"]');
            if (!ok) return;
            ok.disabled = !(String(el.value || '').trim());
        }
    });

    document.addEventListener('click', async (e) => {
        const overlay = document.querySelector('.tg-modal-overlay');
        if (!overlay) return;

        const btn = e.target && e.target.closest ? e.target.closest('[data-action]') : null;
        if (!btn) return;
        const action = btn.getAttribute('data-action') || '';

        if (action === 'nm-close') {
            closeModal();
            return;
        }

        if (action === 'nm-create-group') {
            closeModal();
            showCreateGroupModal();
            return;
        }

        if (action === 'nm-new-contact') {
            closeModal();
            showNewContactModal();
            return;
        }

        if (action === 'nm-create-channel') {
            closeModal();
            showCreateChannelModal();
            return;
        }

        if (action === 'members-close') {
            closeModal();
            return;
        }

        if (action === 'members-back') {
            const prev = pendingCreateChat;
            closeModal();
            if (prev && prev.kind === 'group') showCreateGroupModal(prev.name);
            if (prev && prev.kind === 'channel') showCreateChannelModal(prev.name, prev.desc);
            return;
        }

        if (action === 'member-toggle') {
            const peerId = btn.getAttribute('data-peer-id') || '';
            if (!peerId) return;
            const set = overlay.__selectedPeers;
            if (!(set instanceof Set)) return;
            if (set.has(peerId)) {
                set.delete(peerId);
                btn.classList.remove('is-selected');
            } else {
                set.add(peerId);
                btn.classList.add('is-selected');
            }
            const createBtn = overlay.querySelector('[data-action="members-create"]');
            if (createBtn) createBtn.disabled = (set.size <= 0);
            return;
        }

        if (action === 'members-create') {
            const set = overlay.__selectedPeers;
            const selected = (set instanceof Set) ? Array.from(set) : [];
            if (!selected.length) return;
            const pending = pendingCreateChat;
            if (!pending || !pending.kind || !pending.name) return;
            closeModal();
            const members = selected.map(id => ({ id }));
            createNewChat(pending.kind, pending.name, members);
            pendingCreateChat = null;
            return;
        }

        if (action === 'contact-close' || action === 'contact-cancel') {
            closeModal();
            return;
        }

        if (action === 'group-cancel') {
            closeModal();
            return;
        }

        if (action === 'group-ok') {
            const nameInput = overlay.querySelector('[data-action="group-name"]');
            const name = nameInput ? String(nameInput.value || '').trim() : '';
            if (!name) return;
            pendingCreateChat = { kind: 'group', name };
            closeModal();
            showPickMembersModal();
            return;
        }

        if (action === 'channel-cancel') {
            closeModal();
            return;
        }

        if (action === 'channel-ok') {
            const nameInput = overlay.querySelector('[data-action="channel-name"]');
            const name = nameInput ? String(nameInput.value || '').trim() : '';
            if (!name) return;
            const descInput = overlay.querySelector('[data-action="channel-desc"]');
            const desc = descInput ? String(descInput.value || '').trim() : '';
            pendingCreateChat = { kind: 'channel', name, desc };
            closeModal();
            showPickMembersModal();
            return;
        }

        if (action !== 'contact-ok') return;

        const emailInput = overlay.querySelector('[data-action="contact-email"]');
        const email = emailInput ? normalizeEmailInput(emailInput.value) : '';
        if (!email) {
            if (window.UI && typeof window.UI.toast === 'function') window.UI.toast('Введите email', { type: 'error' });
            return;
        }

        setContactModalBusy(true);
        const user = await findUserByEmail(email);
        if (!user || !user.id) {
            setContactModalBusy(false);
            if (window.UI && typeof window.UI.toast === 'function') window.UI.toast('Пользователь не найден', { type: 'error' });
            return;
        }

        if (String(user.id) === String(currentUser.id)) {
            setContactModalBusy(false);
            if (window.UI && typeof window.UI.toast === 'function') window.UI.toast('Это ваш email', { type: 'error' });
            return;
        }

        closeModal();
        createOrOpenDirectoryItem({
            id: `dir-email-${user.id}`,
            name: user.name || user.username || 'User',
            type: 'user',
            user
        });
    });

    // Initialize
    applyAppearanceSettings();
    addUserProfile();
    renderChats();
    syncThreadsFromServerBestEffort().then(() => {
        renderChats();
    });

    // Ensure correct pane is visible when resizing between mobile/desktop
    window.addEventListener('resize', () => {
        if (!isMobileLayout()) {
            document.body.classList.remove('is-mobile-chat-open');
        } else if (activeChatId) {
            document.body.classList.add('is-mobile-chat-open');
        }
    });
    
    // Make logout function globally available
    window.logout = logout;
    window.openSettings = openSettings;
    })();
});
