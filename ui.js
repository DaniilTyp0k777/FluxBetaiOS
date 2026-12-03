(function () {
    // Tauri bridge (works because src-tauri/tauri.conf.json sets withGlobalTauri: true)
    // Exposes window.Desktop.* helpers for the existing plain HTML/JS frontend.
    (() => {
        const core = globalThis.__TAURI__?.core;
        if (!core?.invoke) return;

        globalThis.Desktop = globalThis.Desktop || {};

        globalThis.Desktop.notify = async (title, body) => {
            return core.invoke('notify', { title: String(title ?? ''), body: String(body ?? '') });
        };

        globalThis.Desktop.autostart = {
            isEnabled: async () => core.invoke('is_autostart_enabled'),
            setEnabled: async (enabled) => core.invoke('set_autostart', { enabled: !!enabled }),
        };
    })();

    const dict = {
        en: {
            brand: 'Flux',
            search_or_start: 'Search or start new chat',
            welcome_title: 'Welcome to Flux',
            welcome_subtitle: 'Start messaging by selecting a chat',
            message_placeholder: 'Message',
            attach: 'Attach',
            emoji: 'Emoji',
            voice_message: 'Voice message',
            send: 'Send',
            back: 'Back',
            settings: 'Settings',
            logout: 'Logout',
            saved: 'Saved',
            sold_out: 'Sold out',
            not_enough_stars: 'Not enough stars',
            gift_sent: 'Gift sent',
            pinned_gifts_limit: 'You can pin up to 10 gifts',
            failed_send_gift: 'Failed to send gift',
            failed_upload_avatar: 'Failed to upload avatar',
            enter_name: 'Enter a name',
            username_taken: 'Username is already taken',
            server_unavailable_offline: 'Server unavailable. Offline mode enabled.',
            account_not_found_signup: 'Account not found. Please sign up.',
            voice_not_supported: 'Voice recording is not supported in this browser.',
            mic_permission_denied: 'Microphone permission denied.',

            sign_in_title: 'Sign in to Flux',
            sign_in_hint: 'Please enter your email.',
            email_label: 'Email',
            email_placeholder: 'Email',
            next: 'Next',
            sign_up: 'Sign up',
            sign_in: 'Sign in',
            full_name_label: 'Full Name',
            username_label: 'Username',
            password_label: 'Password',
            create_password_placeholder: 'Create a password',
            please_enter_email: 'Please enter your email',
            invalid_verification_code: 'Invalid verification code. Please try again.',
            email_taken: 'Email is already registered',
            registration_failed: 'Registration failed. Please try again.',
            verification_failed: 'Verification failed. Please try again.',
            fill_all_fields: 'Please fill in all fields',
            password_min_8: 'Password must be at least 8 characters long',
            code_resent: 'A new verification code has been sent to your email.',

            dont_have_account: "Don't have an account?",
            already_have_account: 'Already have an account?',
            create_account_title: 'Create your account',
            create_account_hint: 'Please enter your details to sign up.',
            verification_title: 'Verification',
            verification_hint: "We've sent a code to your email. Please enter it below.",
            verify: 'Verify',
            didnt_receive_code: "Didn't receive the code?",
            resend_code: 'Resend code',
        },
        ru: {
            brand: 'Flux',
            search_or_start: 'Поиск или новый чат',
            welcome_title: 'Добро пожаловать в Flux',
            welcome_subtitle: 'Выберите чат, чтобы начать общение',
            message_placeholder: 'Сообщение',
            attach: 'Прикрепить',
            emoji: 'Эмодзи',
            voice_message: 'Голосовое сообщение',
            send: 'Отправить',
            back: 'Назад',
            settings: 'Настройки',
            logout: 'Выйти',
            saved: 'Сохранено',
            sold_out: 'Продано',
            not_enough_stars: 'Недостаточно звёзд',
            gift_sent: 'Подарок отправлен',
            pinned_gifts_limit: 'Можно закрепить не более 10 подарков',
            failed_send_gift: 'Не удалось отправить подарок',
            failed_upload_avatar: 'Не удалось загрузить аватар',
            enter_name: 'Введите имя',
            username_taken: 'Юзернейм уже занят',
            server_unavailable_offline: 'Сервер недоступен. Включен локальный режим.',
            account_not_found_signup: 'Аккаунт не найден. Зарегистрируйся.',
            voice_not_supported: 'Запись голосовых не поддерживается в этом браузере.',
            mic_permission_denied: 'Нет доступа к микрофону.',

            sign_in_title: 'Войти в Flux',
            sign_in_hint: 'Введите вашу почту.',
            email_label: 'Email',
            email_placeholder: 'Email',
            next: 'Далее',
            sign_up: 'Регистрация',
            sign_in: 'Войти',
            full_name_label: 'Имя',
            username_label: 'Юзернейм',
            password_label: 'Пароль',
            create_password_placeholder: 'Придумайте пароль',
            please_enter_email: 'Введите почту',
            invalid_verification_code: 'Неверный код. Попробуйте ещё раз.',
            email_taken: 'Почта уже зарегистрирована',
            registration_failed: 'Регистрация не удалась',
            verification_failed: 'Проверка не удалась. Попробуйте ещё раз.',
            fill_all_fields: 'Заполните все поля',
            password_min_8: 'Пароль должен быть не короче 8 символов',
            code_resent: 'Новый код отправлен на вашу почту.',

            dont_have_account: 'Нет аккаунта?',
            already_have_account: 'Уже есть аккаунт?',
            create_account_title: 'Создайте аккаунт',
            create_account_hint: 'Введите данные для регистрации.',
            verification_title: 'Подтверждение',
            verification_hint: 'Мы отправили код на вашу почту. Введите его ниже.',
            verify: 'Подтвердить',
            didnt_receive_code: 'Не пришёл код?',
            resend_code: 'Отправить ещё раз',
        },
        uk: {
            brand: 'Flux',
            search_or_start: 'Пошук або новий чат',
            welcome_title: 'Ласкаво просимо до Flux',
            welcome_subtitle: 'Вибери чат, щоб почати спілкування',
            message_placeholder: 'Повідомлення',
            attach: 'Додати',
            emoji: 'Емодзі',
            voice_message: 'Голосове повідомлення',
            send: 'Надіслати',
            back: 'Назад',
            settings: 'Налаштування',
            logout: 'Вийти',
            saved: 'Збережено',
            sold_out: 'Розпродано',
            not_enough_stars: 'Недостатньо зірок',
            gift_sent: 'Подарунок надіслано',
            pinned_gifts_limit: 'Можна закріпити не більше 10 подарунків',
            failed_send_gift: 'Не вдалося надіслати подарунок',
            failed_upload_avatar: 'Не вдалося завантажити аватар',
            enter_name: 'Введи імʼя',
            username_taken: 'Нікнейм уже зайнятий',
            server_unavailable_offline: 'Сервер недоступний. Увімкнено локальний режим.',
            account_not_found_signup: 'Акаунт не знайдено. Зареєструйся.',
            voice_not_supported: 'Запис голосу не підтримується в цьому браузері.',
            mic_permission_denied: 'Немає доступу до мікрофона.',

            sign_in_title: 'Увійти в Flux',
            sign_in_hint: 'Введи свою пошту.',
            email_label: 'Email',
            email_placeholder: 'Email',
            next: 'Далі',
            sign_up: 'Реєстрація',
            sign_in: 'Увійти',
            full_name_label: 'Імʼя',
            username_label: 'Нікнейм',
            password_label: 'Пароль',
            create_password_placeholder: 'Створи пароль',
            please_enter_email: 'Введи пошту',
            invalid_verification_code: 'Невірний код. Спробуй ще раз.',
            email_taken: 'Пошта вже зареєстрована',
            registration_failed: 'Реєстрація не вдалася',
            verification_failed: 'Перевірка не вдалася. Спробуй ще раз.',
            fill_all_fields: 'Заповни всі поля',
            password_min_8: 'Пароль має бути щонайменше 8 символів',
            code_resent: 'Новий код надіслано на твою пошту.',

            dont_have_account: 'Немає акаунта?',
            already_have_account: 'Вже є акаунт?',
            create_account_title: 'Створи акаунт',
            create_account_hint: 'Введи дані для реєстрації.',
            verification_title: 'Підтвердження',
            verification_hint: 'Ми надіслали код на твою пошту. Введи його нижче.',
            verify: 'Підтвердити',
            didnt_receive_code: 'Не прийшов код?',
            resend_code: 'Надіслати ще раз',
        }
    };

    function getLang() {
        const stored = (localStorage.getItem('fx_lang') || '').toString().trim().toLowerCase();
        if (stored && dict[stored]) return stored;
        const nav = (navigator.language || navigator.userLanguage || 'en').toString().toLowerCase();
        if (nav.startsWith('uk') || nav.startsWith('ua')) return 'uk';
        if (nav.startsWith('ru')) return 'ru';
        return 'en';
    }

    function t(key) {
        const lang = getLang();
        const table = dict[lang] || dict.en;
        if (table && Object.prototype.hasOwnProperty.call(table, key)) return table[key];
        if (dict.en && Object.prototype.hasOwnProperty.call(dict.en, key)) return dict.en[key];
        return key;
    }

    function applyTranslations(root) {
        const r = root || document;
        const nodes = r.querySelectorAll('[data-i18n]');
        nodes.forEach(el => {
            const key = el.getAttribute('data-i18n');
            if (!key) return;
            el.textContent = t(key);
        });

        const placeholders = r.querySelectorAll('[data-i18n-placeholder]');
        placeholders.forEach(el => {
            const key = el.getAttribute('data-i18n-placeholder');
            if (!key) return;
            if ('placeholder' in el) el.placeholder = t(key);
        });

        const titles = r.querySelectorAll('[data-i18n-title]');
        titles.forEach(el => {
            const key = el.getAttribute('data-i18n-title');
            if (!key) return;
            el.setAttribute('title', t(key));
        });

        document.documentElement.setAttribute('lang', getLang());
    }

    function ensureToastRoot() {
        let root = document.querySelector('.fx-toast-root');
        if (root) return root;
        root = document.createElement('div');
        root.className = 'fx-toast-root';
        document.body.appendChild(root);
        return root;
    }

    function toast(message, opts) {
        const options = opts || {};
        const text = (message || '').toString().trim();
        if (!text) return;

        const root = ensureToastRoot();
        const el = document.createElement('div');
        const type = (options.type || 'info').toString();
        el.className = `fx-toast fx-toast-${type}`;
        el.setAttribute('role', 'status');
        el.textContent = text;

        const duration = Number.isFinite(options.duration) ? options.duration : 2600;
        let timer = null;

        const close = () => {
            if (timer) clearTimeout(timer);
            el.classList.add('is-leaving');
            setTimeout(() => {
                try { el.remove(); } catch { }
            }, 180);
        };

        el.addEventListener('click', close);
        root.appendChild(el);

        timer = setTimeout(close, Math.max(800, duration));
    }

    window.UI = {
        t,
        toast,
        getLang,
        applyTranslations,
        notify: (message, type) => {
            toast(message, { type: type || 'info' });
        },
        notifyKey: (key, type) => {
            toast(t(key), { type: type || 'info' });
        },
        setLang: (lang) => {
            const l = (lang || '').toString().trim().toLowerCase();
            if (!dict[l]) return;
            localStorage.setItem('fx_lang', l);
            applyTranslations(document);
        }
    };

    document.addEventListener('DOMContentLoaded', () => {
        applyTranslations(document);
    });
})();
