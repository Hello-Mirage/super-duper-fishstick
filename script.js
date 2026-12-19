(() => {
  const canvas = document.getElementById('heliumCanvas');
  const ctx = canvas.getContext('2d');
  const orbCountEl = document.getElementById('orbCount');
  const motionToggle = document.getElementById('motionToggle');
  const boostBtn = document.getElementById('boostBtn');
  const shareBtn = document.getElementById('shareBtn');
  const elementCard = document.getElementById('elementCard');
  const elementFront = document.getElementById('elementFront');
  const elementBack = document.getElementById('elementBack');
  const terminalLog = document.getElementById('terminalLog');
  const replayBtn = document.getElementById('replayBtn');
  const toastEl = document.getElementById('toast');
  const yearEl = document.getElementById('year');

  const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  let paused = prefersReducedMotion;
  let totalReleased = 0;
  let orbs = [];
  let rafId = null;
  let toastTimer = null;
  let logTimers = [];

  const COLORS = [
    [92, 225, 230],   // cyan
    [167, 139, 250],  // violet
    [244, 114, 182],  // pink
    [147, 197, 253]   // sky
  ];

  const BUILD_LOG = [
    { kind: 'info', tag: '[phone]', text: 'Prompt sent from a smartphone screen' },
    { kind: 'info', tag: '[model]', text: 'Gemini Helium session started' },
    { kind: 'norm', tag: '[build]', text: 'Crafting mobile-first HTML & glass UI' },
    { kind: 'norm', tag: '[synth]', text: 'Adding floating helium orb physics' },
    { kind: 'done', tag: '[ready]', text: 'App live — 0 laptops needed.' }
  ];

  function showToast(message) {
    toastEl.textContent = message;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      toastEl.classList.remove('show');
    }, 2300);
  }

  function resizeCanvas() {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = window.innerWidth * dpr;
    canvas.height = window.innerHeight * dpr;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  function updateOrbCounter() {
    orbCountEl.textContent = String(totalReleased);
  }

  function createOrb(x, y, burst = false) {
    const radius = burst ? 7 + Math.random() * 14 : 6 + Math.random() * 20;
    const color = COLORS[Math.floor(Math.random() * COLORS.length)];
    return {
      x,
      y,
      radius,
      color,
      vx: burst ? (Math.random() - 0.5) * 2.8 : (Math.random() - 0.5) * 0.45,
      vy: burst ? -(1.4 + Math.random() * 2.4) : -(0.35 + Math.random() * 0.85),
      wobble: Math.random() * Math.PI * 2,
      wobbleSpeed: 0.015 + Math.random() * 0.02,
      alpha: burst ? 0.55 + Math.random() * 0.25 : 0.14 + Math.random() * 0.24
    };
  }

  function spawnBurst(x, y, count = 10) {
    if (paused) {
      paused = false;
      syncMotionButton();
      startLoop();
    }
    for (let i = 0; i < count; i += 1) {
      orbs.push(createOrb(x, y, true));
    }
    if (orbs.length > 95) {
      orbs = orbs.slice(orbs.length - 95);
    }
    totalReleased += count;
    updateOrbCounter();
  }

  function seedOrbs() {
    const starter = Math.min(20, Math.max(12, Math.floor(window.innerWidth / 65)));
    orbs = [];
    for (let i = 0; i < starter; i += 1) {
      orbs.push(
        createOrb(
          Math.random() * window.innerWidth,
          Math.random() * window.innerHeight,
          false
        )
      );
    }
    totalReleased = starter;
    updateOrbCounter();
  }

  function drawFrame() {
    const w = window.innerWidth;
    const h = window.innerHeight;
    ctx.clearRect(0, 0, w, h);

    for (let i = orbs.length - 1; i >= 0; i -= 1) {
      const orb = orbs[i];
      if (!paused) {
        orb.wobble += orb.wobbleSpeed;
        orb.x += orb.vx + Math.sin(orb.wobble) * 0.28;
        orb.y += orb.vy;
        orb.vx *= 0.992;

        if (orb.y + orb.radius < -20) {
          if (orbs.length > 26) {
            orbs.splice(i, 1);
            continue;
          }
          orb.y = h + orb.radius + Math.random() * 40;
          orb.x = Math.random() * w;
        }
      }

      const [r, g, b] = orb.color;
      const grad = ctx.createRadialGradient(
        orb.x - orb.radius * 0.3,
        orb.y - orb.radius * 0.3,
        orb.radius * 0.1,
        orb.x,
        orb.y,
        orb.radius
      );
      grad.addColorStop(0, `rgba(255, 255, 255, ${orb.alpha * 0.95})`);
      grad.addColorStop(0.45, `rgba(${r}, ${g}, ${b}, ${orb.alpha * 0.6})`);
      grad.addColorStop(1, `rgba(${r}, ${g}, ${b}, 0)`);

      ctx.beginPath();
      ctx.arc(orb.x, orb.y, orb.radius, 0, Math.PI * 2);
      ctx.fillStyle = grad;
      ctx.fill();
    }

    if (!paused) {
      rafId = requestAnimationFrame(drawFrame);
    }
  }

  function startLoop() {
    cancelAnimationFrame(rafId);
    rafId = requestAnimationFrame(drawFrame);
  }

  function syncMotionButton() {
    motionToggle.textContent = paused ? 'Float' : 'Pause';
    motionToggle.setAttribute('aria-pressed', String(paused));
    motionToggle.setAttribute('aria-label', paused ? 'Resume background orbs' : 'Pause background orbs');
  }

  function playBuildLog() {
    logTimers.forEach(clearTimeout);
    logTimers = [];
    terminalLog.innerHTML = '';

    BUILD_LOG.forEach((entry, index) => {
      const delay = prefersReducedMotion ? 0 : index * 520;
      const timer = setTimeout(() => {
        const line = document.createElement('div');
        line.className = `log-line ${entry.kind}`;

        const tag = document.createElement('span');
        tag.className = 'tag';
        tag.textContent = entry.tag;

        const msg = document.createElement('span');
        msg.textContent = entry.text;

        line.append(tag, msg);
        terminalLog.appendChild(line);
      }, delay);
      logTimers.push(timer);
    });
  }

  function updateDeviceStats() {
    const w = window.innerWidth;
    const h = window.innerHeight;
    const orientation = w >= h ? 'Landscape' : 'Portrait';
    const isTouch = window.matchMedia('(pointer: coarse)').matches || navigator.maxTouchPoints > 0;
    const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;

    let label = 'Desktop';
    if (w < 640) label = 'Mobile Phone';
    else if (w < 1024) label = 'Tablet / Compact';

    document.getElementById('viewportStat').textContent = `${w} × ${h}px`;
    document.getElementById('orientationStat').textContent = orientation;
    document.getElementById('inputStat').textContent = isTouch ? 'Touch' : 'Pointer';
    document.getElementById('themeStat').textContent = prefersDark ? 'Dark' : 'Light';
    document.getElementById('deviceBadge').textContent = label;
  }

  // Event listeners
  motionToggle.addEventListener('click', (event) => {
    event.stopPropagation();
    paused = !paused;
    syncMotionButton();
    if (paused) {
      cancelAnimationFrame(rafId);
      drawFrame();
    } else {
      startLoop();
    }
  });

  boostBtn.addEventListener('click', (event) => {
    event.stopPropagation();
    const rect = boostBtn.getBoundingClientRect();
    spawnBurst(rect.left + rect.width / 2, rect.top, 14);
    showToast('Helium burst released!');
  });

  shareBtn.addEventListener('click', async (event) => {
    event.stopPropagation();
    const shareText = 'This interactive web app was made using Gemini Helium and built straight from a phone!';
    if (navigator.share) {
      try {
        await navigator.share({
          title: 'Gemini Helium × Phone Build',
          text: shareText,
          url: window.location.href
        });
        return;
      } catch {
        // User canceled or share unavailable; fall through to clipboard.
      }
    }

    try {
      await navigator.clipboard.writeText(shareText);
      showToast('Copied proof message to clipboard');
    } catch {
      showToast('Made with Gemini Helium from a phone!');
    }
  });

  elementCard.addEventListener('click', (event) => {
    event.stopPropagation();
    const showingSpecs = !elementBack.hidden;
    elementBack.hidden = showingSpecs;
    elementFront.hidden = !showingSpecs;
    const rect = elementCard.getBoundingClientRect();
    spawnBurst(rect.left + rect.width / 2, rect.top + rect.height / 2, 6);
  });

  replayBtn.addEventListener('click', (event) => {
    event.stopPropagation();
    playBuildLog();
  });

  document.addEventListener('pointerdown', (event) => {
    if (event.target.closest('button, a')) return;
    spawnBurst(event.clientX, event.clientY, 5);
  });

  window.addEventListener('resize', () => {
    resizeCanvas();
    updateDeviceStats();
    if (paused) drawFrame();
  });

  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', updateDeviceStats);

  // Initialize
  yearEl.textContent = String(new Date().getFullYear());
  resizeCanvas();
  seedOrbs();
  syncMotionButton();
  updateDeviceStats();
  playBuildLog();

  if (paused) {
    drawFrame();
  } else {
    startLoop();
  }
})();
