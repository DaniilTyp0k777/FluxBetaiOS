// DOM Elements
const signInForm = document.getElementById('signin-form');
const signUpForm = document.getElementById('signup-form');
const verificationForm = document.getElementById('verification-form');
const codeInputs = document.querySelectorAll('.code-input');

let pendingSignUp = null;
let pendingSignIn = null;
let verificationCode = '';
let sessionId = null;
let isVerifying = false;

function fallbackToast(message, type) {
    try {
        const text = (message || '').toString().trim();
        if (!text) return;
        let root = document.querySelector('.fx-toast-root');
        if (!root) {
            root = document.createElement('div');
            root.className = 'fx-toast-root';
            document.body.appendChild(root);
        }
        const el = document.createElement('div');
        const t = (type || 'info').toString();
        el.className = `fx-toast fx-toast-${t}`;
        el.textContent = text;
        root.appendChild(el);
        setTimeout(() => {
            el.classList.add('is-leaving');
            setTimeout(() => {
                try { el.remove(); } catch { }
            }, 180);
        }, 2600);
    } catch {
        return;
    }
}

function notify(message, type) {
    const text = (message || '').toString();
    if (window.UI && typeof window.UI.toast === 'function') {
        window.UI.toast(text, { type: type || 'info' });
        return;
    }
    fallbackToast(text, type || 'info');
}

function notifyKey(key, type) {
    if (window.UI && typeof window.UI.notifyKey === 'function') {
        window.UI.notifyKey(key, type || 'info');
        return;
    }
    notify((key || '').toString(), type);
}

function showTestCode(code) {
    const el = document.getElementById('test-code');
    if (!el) return;
    const safe = (code || '').toString();
    el.textContent = safe ? `Код: ${safe}` : '';
    el.style.display = safe ? 'block' : 'none';
}

function showSuccessAndRedirect(message, url) {
    const msg = (message || '').toString().trim();
    const target = (url || 'index.html').toString();

    signInForm.style.display = 'none';
    signUpForm.style.display = 'none';
    verificationForm.style.display = 'block';

    const h2 = verificationForm.querySelector('h2');
    const p = verificationForm.querySelector('p');
    if (h2) h2.textContent = 'Готово';
    if (p) p.textContent = msg || 'Успешно';

    const codeWrap = verificationForm.querySelector('.verification-code');
    if (codeWrap) codeWrap.style.display = 'none';

    const resend = verificationForm.querySelector('.resend-code');
    if (resend) resend.style.display = 'none';

    const btn = verificationForm.querySelector('button');
    if (btn) {
        btn.style.display = 'none';
        btn.disabled = true;
    }

    setTimeout(() => {
        window.location.href = target;
    }, 700);
}

function getApiBase() {
    const b = (window.API_BASE || '').toString().trim();
    return b;
}

function isOfflineMode() {
    return !getApiBase();
}

function loadLocalUsers() {
    try {
        const users = JSON.parse(localStorage.getItem('telegramUsers')) || [];
        return Array.isArray(users) ? users : [];
    } catch {
        return [];
    }
}

function saveLocalUsers(users) {
    localStorage.setItem('telegramUsers', JSON.stringify(users || []));
}

function createLocalSession(user) {
    const session = {
        token: `local_${Date.now()}_${Math.random().toString(16).slice(2)}`,
        userId: user.id,
        createdAt: new Date().toISOString(),
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString()
    };
    localStorage.setItem('telegramSession', JSON.stringify(session));
}

function saveSessionToken(token) {
    const session = {
        token: String(token || ''),
        createdAt: new Date().toISOString(),
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString()
    };
    localStorage.setItem('telegramSession', JSON.stringify(session));
}

function clearSessionToken() {
    localStorage.removeItem('telegramSession');
}

async function checkSessionValid() {
    const session = validateSession();
    if (!session || !session.token) return false;
    try {
        const resp = await fetch(`${getApiBase()}/api/me`, {
            headers: { Authorization: `Bearer ${session.token}` }
        });
        return resp.ok;
    } catch {
        return false;
    }
}

// Password hashing using Web Crypto API
async function hashPassword(password) {
    const encoder = new TextEncoder();
    const data = encoder.encode(password);
    const salt = crypto.getRandomValues(new Uint8Array(16));
    
    const key = await crypto.subtle.importKey(
        'raw',
        data,
        { name: 'PBKDF2' },
        false,
        ['deriveBits', 'deriveKey']
    );
    
    const derivedKey = await crypto.subtle.deriveKey(
        {
            name: 'PBKDF2',
            salt: salt,
            iterations: 100000,
            hash: 'SHA-256'
        },
        key,
        { name: 'AES-GCM', length: 256 },
        true,
        ['encrypt', 'decrypt']
    );
    
    const exportedKey = await crypto.subtle.exportKey('raw', derivedKey);
    const hashArray = new Uint8Array(exportedKey);
    
    // Combine salt and hash
    const combined = new Uint8Array(salt.length + hashArray.length);
    combined.set(salt);
    combined.set(hashArray, salt.length);
    
    return btoa(String.fromCharCode(...combined));
}

// Verify password
async function verifyPassword(password, storedHash) {
    try {
        const combined = new Uint8Array(
            atob(storedHash).split('').map(char => char.charCodeAt(0))
        );
        
        const salt = combined.slice(0, 16);
        const storedHashArray = combined.slice(16);
        
        const encoder = new TextEncoder();
        const data = encoder.encode(password);
        
        const key = await crypto.subtle.importKey(
            'raw',
            data,
            { name: 'PBKDF2' },
            false,
            ['deriveBits', 'deriveKey']
        );
        
        const derivedKey = await crypto.subtle.deriveKey(
            {
                name: 'PBKDF2',
                salt: salt,
                iterations: 100000,
                hash: 'SHA-256'
            },
            key,
            { name: 'AES-GCM', length: 256 },
            true,
            ['encrypt', 'decrypt']
        );
        
        const exportedKey = await crypto.subtle.exportKey('raw', derivedKey);
        const hashArray = new Uint8Array(exportedKey);
        
        // Compare hashes
        if (hashArray.length !== storedHashArray.length) return false;
        
        for (let i = 0; i < hashArray.length; i++) {
            if (hashArray[i] !== storedHashArray[i]) return false;
        }
        
        return true;
    } catch (error) {
        console.error('Password verification error:', error);
        return false;
    }
}

// Generate session token
function generateSessionToken() {
    const array = new Uint8Array(32);
    crypto.getRandomValues(array);
    return btoa(String.fromCharCode(...array));
}

// Create session
function createSession(user) {
    const token = generateSessionToken();
    const session = {
        token,
        userId: user.id,
        createdAt: new Date().toISOString(),
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString() // 24 hours
    };
    
    // Store session
    localStorage.setItem('telegramSession', JSON.stringify(session));
    return token;
}

// Validate session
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

// Show Sign Up Form
function showSignUp() {
    signInForm.style.display = 'none';
    signUpForm.style.display = 'block';
    verificationForm.style.display = 'none';
}

// Show Sign In Form
function showSignIn() {
    signInForm.style.display = 'block';
    signUpForm.style.display = 'none';
    verificationForm.style.display = 'none';
}

// Show Verification Form
function showVerification() {
    signInForm.style.display = 'none';
    signUpForm.style.display = 'none';
    verificationForm.style.display = 'block';
    
    // Focus first code input
    if (codeInputs.length > 0) {
        codeInputs[0].focus();
    }
}

// Generate a random 5-digit verification code
function generateVerificationCode() {
    return Math.floor(10000 + Math.random() * 90000).toString();
}

// Send verification code (simulated SMS)
function sendCode() {
    const email = document.getElementById('email').value.trim();
    
    if (!email) {
        notifyKey('please_enter_email', 'error');
        return;
    }

    pendingSignIn = { email };
    pendingSignUp = null;
    
    // Generate verification code
    verificationCode = generateVerificationCode();

    showTestCode(verificationCode);
    
    // Simulate SMS sending (in production, this would be an API call)
    console.log(`Email sent to ${email}: Your verification code is ${verificationCode}`);
    
    // Show code in console for testing (remove in production)
    console.log(`Verification code for testing: ${verificationCode}`);
    
    // Show verification form
    showVerification();
    setupCodeInputs();
}

// Setup code input fields
function setupCodeInputs() {
    codeInputs.forEach((input, index) => {
        // Only allow numbers
        input.addEventListener('input', (e) => {
            e.target.value = e.target.value.replace(/\D/g, '');
            
            // Move to next input
            if (e.target.value && index < codeInputs.length - 1) {
                codeInputs[index + 1].focus();
            }
            
            // Check if all inputs are filled
            checkCodeFilled();
        });
        
        // Handle backspace
        input.addEventListener('keydown', (e) => {
            if (e.key === 'Backspace' && !e.target.value && index > 0) {
                codeInputs[index - 1].focus();
            }
        });
    });
}

// Check if all code digits are filled
function checkCodeFilled() {
    const code = Array.from(codeInputs).map(input => input.value).join('');
    if (code.length === codeInputs.length) {
        verifyCode();
    }
}

// Verify the entered code
async function verifyCode() {
    if (isVerifying) return;
    isVerifying = true;
    const enteredCode = Array.from(codeInputs).map(input => input.value).join('');
    
    // Allow any 5-digit code for testing (remove this in production)
    if (enteredCode.length === 5 && /^\d{5}$/.test(enteredCode)) {
        console.log(`Test mode: Accepting code ${enteredCode}`);
    } else if (enteredCode !== verificationCode) {
        notifyKey('invalid_verification_code', 'error');
        isVerifying = false;
        return;
    }
    
    try {
        if (pendingSignUp) {
            if (isOfflineMode()) {
                const users = loadLocalUsers();
                const username = (pendingSignUp.username || '').toString().trim().replace(/^@/, '');
                const email = (pendingSignUp.email || '').toString().trim().toLowerCase();

                const taken = users.some(u => (u.username || '').toLowerCase() === username.toLowerCase());
                if (taken) {
                    notifyKey('username_taken', 'error');
                    showSignUp();
                    isVerifying = false;
                    return;
                }
                const emailTaken = users.some(u => String(u.email || '').trim().toLowerCase() === email);
                if (emailTaken) {
                    notifyKey('email_taken', 'error');
                    showSignUp();
                    isVerifying = false;
                    return;
                }

                const user = {
                    id: String(Date.now()),
                    name: pendingSignUp.name,
                    email,
                    username,
                    avatarDataUrl: null,
                    createdAt: new Date().toISOString()
                };
                users.push(user);
                saveLocalUsers(users);
                createLocalSession(user);
                showSuccessAndRedirect('Регистрация успешна. Открываю сообщения…', 'index.html');
                return;
            }

            try {
                const resp = await fetch(`${getApiBase()}/api/auth/signup`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(pendingSignUp)
                });
                const data = await resp.json().catch(() => ({}));
                if (!resp.ok) {
                    if (data && data.error === 'username_taken') notifyKey('username_taken', 'error');
                    else if (data && data.error === 'email_taken') notifyKey('email_taken', 'error');
                    else notifyKey('registration_failed', 'error');
                    showSignUp();
                    isVerifying = false;
                    return;
                }
                saveSessionToken(data.token);
                showSuccessAndRedirect('Регистрация успешна. Открываю сообщения…', 'index.html');
                return;
            } catch {
                notifyKey('server_unavailable_offline', 'error');
                window.API_BASE = '';
                localStorage.removeItem('tg_api_base');
                const users = loadLocalUsers();
                const username = (pendingSignUp.username || '').toString().trim().replace(/^@/, '');
                const email = (pendingSignUp.email || '').toString().trim().toLowerCase();
                const user = {
                    id: String(Date.now()),
                    name: pendingSignUp.name,
                    email,
                    username,
                    avatarDataUrl: null,
                    createdAt: new Date().toISOString()
                };
                users.push(user);
                saveLocalUsers(users);
                createLocalSession(user);
                showSuccessAndRedirect('Регистрация успешна. Открываю сообщения…', 'index.html');
                return;
            }
        }

        const email = pendingSignIn ? pendingSignIn.email : document.getElementById('email').value.trim();
        if (isOfflineMode()) {
            const users = loadLocalUsers();
            const u = users.find(x => String((x && x.email) || '').trim().toLowerCase() === String(email || '').trim().toLowerCase());
            if (!u) {
                notifyKey('account_not_found_signup', 'error');
                showSignUp();
                isVerifying = false;
                return;
            }
            createLocalSession(u);
            window.location.href = 'index.html';
            return;
        }

        try {
            const resp = await fetch(`${getApiBase()}/api/auth/signin`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ email })
            });
            const data = await resp.json().catch(() => ({}));
            if (!resp.ok) {
                notifyKey('account_not_found_signup', 'error');
                showSignUp();
                isVerifying = false;
                return;
            }
            saveSessionToken(data.token);
            window.location.href = 'index.html';
        } catch {
            notifyKey('server_unavailable_offline', 'error');
            window.API_BASE = '';
            localStorage.removeItem('tg_api_base');
            const users = loadLocalUsers();
            const u = users.find(x => String((x && x.email) || '').trim().toLowerCase() === String(email || '').trim().toLowerCase());
            if (!u) {
                notifyKey('account_not_found_signup', 'error');
                showSignUp();
                isVerifying = false;
                return;
            }
            createLocalSession(u);
            window.location.href = 'index.html';
        }
    } catch (error) {
        console.error('Verification error:', error);
        notifyKey('verification_failed', 'error');
        isVerifying = false;
    }
}

// Handle sign up
async function signUp() {
    const name = document.getElementById('signup-name').value.trim();
    const email = document.getElementById('signup-email').value.trim();
    const username = document.getElementById('signup-username').value.trim();
    const password = document.getElementById('signup-password').value;
    
    // Basic validation
    if (!name || !email || !username || !password) {
        notifyKey('fill_all_fields', 'error');
        return;
    }
    
    if (password.length < 8) {
        notifyKey('password_min_8', 'error');
        return;
    }
    
    try {
        pendingSignUp = {
            name,
            email,
            username,
            password
        };
        pendingSignIn = null;
        
        // Generate and send verification code
        verificationCode = generateVerificationCode();
        console.log(`Verification code for ${email}: ${verificationCode}`);

        showTestCode(verificationCode);
        
        // Show verification form
        showVerification();
        setupCodeInputs();
    } catch (error) {
        console.error('Registration error:', error);
        notifyKey('registration_failed', 'error');
    }
}

// Resend verification code
function resendCode() {
    // Generate new verification code
    verificationCode = generateVerificationCode();

    showTestCode(verificationCode);
    
    // Get current email
    const email = pendingSignUp ? pendingSignUp.email : (pendingSignIn ? pendingSignIn.email : document.getElementById('email').value.trim());
    
    // Simulate SMS resending
    console.log(`Email resent to ${email}: Your new verification code is ${verificationCode}`);
    
    // Show code in console for testing (remove in production)
    console.log(`New verification code for testing: ${verificationCode}`);
    
    // Clear inputs
    codeInputs.forEach(input => {
        input.value = '';
    });
    
    // Focus first input
    if (codeInputs.length > 0) {
        codeInputs[0].focus();
    }
    
    notifyKey('code_resent', 'success');
}

// Initialize the app
function init() {
    // Check if user is already authenticated
    (async () => {
        const session = validateSession();
        if (!session) return;

        if (isOfflineMode()) {
            if (session && session.userId) {
                window.location.href = 'index.html';
            }
            return;
        }

        const ok = await checkSessionValid();
        if (ok) {
            window.location.href = 'index.html';
            return;
        }

        clearSessionToken();
    })();
    
    // Set up event listeners
    document.querySelectorAll('.code-input').forEach((input, index) => {
        input.addEventListener('input', (e) => {
            if (e.target.value && index < codeInputs.length - 1) {
                codeInputs[index + 1].focus();
            }
        });
    });
}

// Run initialization when DOM is loaded
document.addEventListener('DOMContentLoaded', init);
