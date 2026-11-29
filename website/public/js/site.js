// Spirit OS site: menu, tabs, download picker, "Upgrade / Roll back" headline.
(() => {
    const bar = document.querySelector('[data-topbar]');
    const onScroll = () => bar && bar.classList.toggle('scrolled', window.scrollY > 10);
    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();

    const toggle = (button, target) => {
        if (!button || !target) return;
        button.addEventListener('click', () => {
            const open = target.classList.toggle('open');
            button.setAttribute('aria-expanded', String(open));
        });
    };
    toggle(document.querySelector('[data-menu-toggle]'), document.querySelector('[data-nav]'));
    toggle(document.querySelector('[data-docs-toggle]'), document.querySelector('[data-docs-list]'));
    document.querySelectorAll('[data-nav] a').forEach(a => a.addEventListener('click', () => {
        document.querySelector('[data-nav]').classList.remove('open');
    }));

    document.querySelectorAll('[data-tabs]').forEach(box => {
        const buttons = box.querySelectorAll('[data-tab]');
        buttons.forEach(button => button.addEventListener('click', () => {
            buttons.forEach(b => b.setAttribute('aria-selected', String(b === button)));
            box.querySelectorAll('[data-panel]').forEach(p => { p.hidden = p.dataset.panel !== button.dataset.tab; });
        }));
    });

    const picker = document.querySelector('[data-picker]');
    if (picker) {
        const choices = picker.querySelectorAll('[data-choice]');
        const pick = key => {
            choices.forEach(c => c.setAttribute('aria-checked', String(c.dataset.choice === key)));
            picker.querySelectorAll('[data-result]').forEach(r => { r.hidden = r.dataset.result !== key; });
        };
        choices.forEach(c => c.addEventListener('click', () => pick(c.dataset.choice)));
        const fromHash = new URLSearchParams(location.hash.split('?')[1] || '').get('edition');
        if (fromHash) pick(fromHash);
    }

    const flip = document.querySelector('[data-flip]');
    if (flip && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
        const words = flip.dataset.flip.split('|');
        let i = 0;
        setInterval(() => {
            i = (i + 1) % words.length;
            flip.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200 }).onfinish = () => {
                flip.textContent = words[i];
                flip.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 200 });
            };
        }, 2600);
    }

    // Forum: ask before deleting or banning.
    document.addEventListener('submit', (e) => {
        const msg = e.target.dataset && e.target.dataset.confirm;
        if (msg && !confirm(msg)) e.preventDefault();
    });
})();
