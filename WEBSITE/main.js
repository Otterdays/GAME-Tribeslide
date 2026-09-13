// TRIBESLIDE — Advanced Momentum & Combat Physics Lab

// --- 1. Sound Synthesis Engine (Web Audio API) ---
let audioCtx = null;
let sfxEnabled = true;

function initAudio() {
  if (!audioCtx) {
    const AudioContext = window.AudioContext || window.webkitAudioContext;
    if (AudioContext) {
      audioCtx = new AudioContext();
    }
  }
  if (audioCtx && audioCtx.state === 'suspended') {
    audioCtx.resume();
  }
}

function playTone(freq, type, duration, gainVal, freqSlide) {
  if (!sfxEnabled || !audioCtx) return;
  try {
    const osc = audioCtx.createOscillator();
    const gain = audioCtx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, audioCtx.currentTime);
    if (freqSlide) {
      osc.frequency.exponentialRampToValueAtTime(Math.max(10, freqSlide), audioCtx.currentTime + duration);
    }
    gain.gain.setValueAtTime(gainVal || 0.1, audioCtx.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + duration);
    osc.connect(gain);
    gain.connect(audioCtx.destination);
    osc.start();
    osc.stop(audioCtx.currentTime + duration);
  } catch(e) {}
}

function playLaserSfx() {
  initAudio();
  playTone(850, 'sawtooth', 0.12, 0.08, 120);
}

function playExplosionSfx() {
  initAudio();
  playTone(180, 'square', 0.35, 0.14, 30);
}

function playCollectSfx() {
  initAudio();
  playTone(580, 'sine', 0.15, 0.09, 880);
}

function playSonicBoomSfx() {
  initAudio();
  playTone(280, 'triangle', 0.45, 0.18, 45);
}

function playShrineBoostSfx() {
  initAudio();
  playTone(440, 'sine', 0.25, 0.12, 1100);
}

const soundToggleBtn = document.getElementById('soundToggleBtn');
const soundIcon = document.getElementById('soundIcon');
if (soundToggleBtn) {
  soundToggleBtn.addEventListener('click', () => {
    initAudio();
    sfxEnabled = !sfxEnabled;
    soundToggleBtn.classList.toggle('muted', !sfxEnabled);
    if (soundIcon) soundIcon.textContent = sfxEnabled ? '🔊' : '🔇';
  });
}

// --- 2. Promo Gallery Switcher ---
const galleryThumbs = document.querySelectorAll('.gallery-thumb');
const mainPromoImg = document.getElementById('mainPromoImg');
const promoTitle = document.getElementById('promoTitle');
const promoDesc = document.getElementById('promoDesc');

galleryThumbs.forEach(thumb => {
  thumb.addEventListener('click', () => {
    initAudio();
    galleryThumbs.forEach(t => t.classList.remove('active'));
    thumb.classList.add('active');

    const imgSrc = thumb.dataset.img;
    const title = thumb.dataset.title;
    const desc = thumb.dataset.desc;

    if (mainPromoImg && imgSrc) {
      mainPromoImg.src = imgSrc;
    }
    if (promoTitle && title) {
      promoTitle.textContent = title;
    }
    if (promoDesc && desc) {
      promoDesc.textContent = desc;
    }
  });
});

// --- 3. Tab Navigation System ---
const tabButtons = document.querySelectorAll('.tab-btn');
const panels = document.querySelectorAll('.hud-panel');

tabButtons.forEach(btn => {
  btn.addEventListener('click', () => {
    initAudio();
    const target = btn.dataset.tab;
    
    tabButtons.forEach(b => b.classList.remove('active'));
    panels.forEach(p => p.classList.remove('active'));

    btn.classList.add('active');
    const targetPanel = document.getElementById(`tab-${target}`);
    if (targetPanel) {
      targetPanel.classList.add('active');
      
      // If switching to momentum lab, resize canvas
      if (target === 'flightlab' && typeof fitCanvas === 'function') {
        setTimeout(fitCanvas, 50);
      }
    }
  });
});

// --- 2. Launch Modal Control ---
window.launchGameModal = function() {
  document.getElementById('launchModal')?.classList.add('open');
};

window.closeModal = function() {
  document.getElementById('launchModal')?.classList.remove('open');
};

// Close on backdrop click
document.getElementById('launchModal')?.addEventListener('click', (e) => {
  if (e.target.id === 'launchModal') closeModal();
});


// --- 3. Perk Matrix Calculator ---
const PERK_DATA = {
  vitality:    { name: "VITALITY",    cost: 12, max: 5, desc: "+25 Max HP per rank", level: 0 },
  thrusters:   { name: "THRUSTERS",   cost: 15, max: 5, desc: "+18% Jet & +4 Thrust", level: 0 },
  slide:       { name: "SLIDE",       cost: 14, max: 5, desc: "+12% Ski Top Velocity", level: 0 },
  overcharge:  { name: "OVERCHARGE",  cost: 20, max: 5, desc: "+15% Pulse Hitscan DMG", level: 0 },
  survivalist: { name: "SURVIVALIST", cost: 18, max: 3, desc: "+0.8 HP/s Passive Regen", level: 0 },
  scavenger:   { name: "SCAVENGER",   cost: 10, max: 3, desc: "+25% Core Drop Yield", level: 0 }
};

let userCores = 100;

function getPerkCost(key) {
  const p = PERK_DATA[key];
  return p.cost + p.level * 4;
}

function renderPerks() {
  const grid = document.getElementById('perksGrid');
  const balanceEl = document.getElementById('coreBalance');
  if (!grid || !balanceEl) return;

  balanceEl.textContent = userCores;
  grid.innerHTML = '';

  Object.keys(PERK_DATA).forEach(key => {
    const p = PERK_DATA[key];
    const cost = getPerkCost(key);
    const isMax = p.level >= p.max;
    const canAfford = userCores >= cost && !isMax;

    const card = document.createElement('div');
    card.className = 'compact-perk-card';
    card.innerHTML = `
      <div class="perk-top">
        <strong>${p.name}</strong>
        <span>L${p.level}/${p.max}</span>
      </div>
      <p class="perk-desc">${p.desc}</p>
      <div class="perk-bot">
        <span class="perk-cost-tag">${isMax ? 'MAX' : cost + ' ⬡'}</span>
        <button class="btn-upgrade" ${!canAfford ? 'disabled' : ''} onclick="buyPerk('${key}')">
          ${isMax ? 'ACTIVE' : '+ UPGRADE'}
        </button>
      </div>
    `;
    grid.appendChild(card);
  });

  renderSpecs();
}

window.buyPerk = function(key) {
  initAudio();
  const p = PERK_DATA[key];
  const cost = getPerkCost(key);
  if (userCores >= cost && p.level < p.max) {
    userCores -= cost;
    p.level++;
    playCollectSfx();
    renderPerks();
  }
};

function renderSpecs() {
  const specsEl = document.getElementById('specsOutput');
  if (!specsEl) return;

  const maxHp = 100 + PERK_DATA.vitality.level * 25;
  const topSpeed = (42 * (1.0 + PERK_DATA.slide.level * 0.12)).toFixed(1);
  const jetMult = (1.0 + PERK_DATA.thrusters.level * 0.18).toFixed(2);
  const dmgBonus = `+${PERK_DATA.overcharge.level * 15}%`;
  const regenRate = `${(PERK_DATA.survivalist.level * 0.8).toFixed(1)} HP/s`;

  specsEl.innerHTML = `
    <div class="spec-node"><span class="k">INTEGRITY</span><span class="v">${maxHp} HP</span></div>
    <div class="spec-node"><span class="k">TOP SKI VELOCITY</span><span class="v cyan">${topSpeed} KPH</span></div>
    <div class="spec-node"><span class="k">JET THRUST</span><span class="v">${jetMult}x</span></div>
    <div class="spec-node"><span class="k">PULSE DAMAGE</span><span class="v">${dmgBonus}</span></div>
    <div class="spec-node"><span class="k">REGEN</span><span class="v">${regenRate}</span></div>
  `;
}

document.getElementById('addCoresBtn')?.addEventListener('click', () => {
  initAudio();
  userCores += 50;
  playCollectSfx();
  renderPerks();
});

document.getElementById('resetPerksBtn')?.addEventListener('click', () => {
  initAudio();
  Object.keys(PERK_DATA).forEach(k => PERK_DATA[k].level = 0);
  userCores = 100;
  renderPerks();
});

renderPerks();


// --- 4. ADVANCED MOMENTUM & COMBAT SIMULATION LAB ---
const canvas = document.getElementById('physicsCanvas');
let fitCanvas = () => {};

if (canvas) {
  const ctx = canvas.getContext('2d');
  
  fitCanvas = function() {
    if (!canvas.parentElement) return;
    const rect = canvas.parentElement.getBoundingClientRect();
    canvas.width = Math.floor(rect.width) || 700;
    canvas.height = Math.floor(rect.height) || 380;
  };

  fitCanvas();
  window.addEventListener('resize', fitCanvas);

  let slopeGrade = 38;
  let jetTuning = 1.0;
  let gravScale = 1.0;
  let maxDrones = 4;

  let isSkiing = false;
  let isJetting = false;
  let airTilt = 0;

  let cameraX = 0;
  let cameraY = 0;
  let screenShake = 0;
  let lastMachTrigger = 0;
  let harvestedCores = 0;

  const player = {
    worldX: 100,
    worldY: 100,
    vx: 18,
    vy: 0,
    energy: 100,
    maxEnergy: 100,
    heat: 0,
    onGround: false,
    trail: []
  };

  const drones = [];
  const droneLasers = [];
  const pulseBeams = [];
  const worldCores = [];
  const crystals = [];
  const shrines = [];
  const particles = [];
  const shockwaves = [];

  function getTerrainHeight(wx) {
    const scale = slopeGrade * 2.8;
    const h1 = Math.sin(wx * 0.0035) * scale;
    const h2 = Math.sin(wx * 0.009 + 1.2) * (scale * 0.45);
    const h3 = Math.cos(wx * 0.0015) * (scale * 0.3);
    const cliff = Math.sin(wx * 0.02) * (scale * 0.12);
    return 320 + h1 + h2 + h3 + cliff;
  }

  function getTerrainSlope(wx) {
    const dx = 2.0;
    return (getTerrainHeight(wx + dx) - getTerrainHeight(wx - dx)) / (dx * 2);
  }

  let maxGeneratedX = -1000;
  function ensureWorldGen(toX) {
    while (maxGeneratedX < toX + 1600) {
      maxGeneratedX += 400;
      
      if (Math.random() < 0.65) {
        crystals.push({
          x: maxGeneratedX + Math.random() * 200,
          y: getTerrainHeight(maxGeneratedX) - 10,
          size: 14 + Math.random() * 8,
          active: true
        });
      }

      if (Math.random() < 0.25) {
        shrines.push({
          x: maxGeneratedX + Math.random() * 250,
          y: getTerrainHeight(maxGeneratedX) - 30,
          width: 36,
          pulse: 0
        });
      }

      if (drones.length < maxDrones && Math.random() < 0.7) {
        drones.push({
          x: maxGeneratedX + 200 + Math.random() * 300,
          y: getTerrainHeight(maxGeneratedX) - 120 - Math.random() * 80,
          baseY: getTerrainHeight(maxGeneratedX) - 140,
          vx: (Math.random() - 0.5) * 6,
          hp: 35,
          maxHp: 35,
          shootTimer: Math.random() * 2.0 + 1.0,
          bobPhase: Math.random() * Math.PI * 2
        });
      }
    }
  }

  const hudSpeed = document.getElementById('hudSpeed');
  const hudState = document.getElementById('hudState');
  const hudEnergy = document.getElementById('hudEnergy');
  const hudHeat = document.getElementById('hudHeat');
  const hudScore = document.getElementById('hudScore');
  const droneCountBadge = document.getElementById('droneCountBadge');

  const btnSki = document.getElementById('btnSki');
  const btnJet = document.getElementById('btnJet');
  const btnShoot = document.getElementById('btnShoot');
  const btnReset = document.getElementById('btnReset');

  const slopeSlider = document.getElementById('slopeSlider');
  const slopeVal = document.getElementById('slopeVal');
  const jetPowerSlider = document.getElementById('jetPowerSlider');
  const jetPowerVal = document.getElementById('jetPowerVal');
  const gravSlider = document.getElementById('gravSlider');
  const gravVal = document.getElementById('gravVal');
  const droneDensitySlider = document.getElementById('droneDensitySlider');
  const droneDensityVal = document.getElementById('droneDensityVal');

  slopeSlider?.addEventListener('input', (e) => {
    slopeGrade = parseInt(e.target.value, 10);
    if (slopeVal) slopeVal.textContent = slopeGrade + '°';
  });

  jetPowerSlider?.addEventListener('input', (e) => {
    jetTuning = parseInt(e.target.value, 10) / 100;
    if (jetPowerVal) jetPowerVal.textContent = e.target.value + '%';
  });

  gravSlider?.addEventListener('input', (e) => {
    gravScale = parseInt(e.target.value, 10) / 100;
    if (gravVal) gravVal.textContent = gravScale.toFixed(1) + 'x';
  });

  droneDensitySlider?.addEventListener('input', (e) => {
    maxDrones = parseInt(e.target.value, 10);
    const labels = ['Low', 'Low', 'Med', 'Med', 'High', 'High', 'Swarm', 'Swarm', 'Insane', 'Insane'];
    if (droneDensityVal) droneDensityVal.textContent = labels[maxDrones - 1] || `${maxDrones}`;
    if (droneCountBadge) droneCountBadge.textContent = `${maxDrones} DRONES`;
  });

  const presetBtns = document.querySelectorAll('.preset-btn');
  presetBtns.forEach(pBtn => {
    pBtn.addEventListener('click', () => {
      initAudio();
      presetBtns.forEach(b => b.classList.remove('active'));
      pBtn.classList.add('active');

      const mode = pBtn.dataset.preset;
      if (mode === 'valleys') {
        slopeGrade = 38;
        jetTuning = 1.0;
        gravScale = 1.0;
        maxDrones = 4;
      } else if (mode === 'mach') {
        slopeGrade = 60;
        jetTuning = 1.8;
        gravScale = 1.25;
        maxDrones = 3;
      } else if (mode === 'gauntlet') {
        slopeGrade = 42;
        jetTuning = 1.2;
        gravScale = 1.0;
        maxDrones = 8;
      } else if (mode === 'moon') {
        slopeGrade = 30;
        jetTuning = 2.2;
        gravScale = 0.35;
        maxDrones = 2;
      }

      if (slopeSlider) slopeSlider.value = slopeGrade;
      if (slopeVal) slopeVal.textContent = slopeGrade + '°';
      if (jetPowerSlider) jetPowerSlider.value = Math.floor(jetTuning * 100);
      if (jetPowerVal) jetPowerVal.textContent = Math.floor(jetTuning * 100) + '%';
      if (gravSlider) gravSlider.value = Math.floor(gravScale * 100);
      if (gravVal) gravVal.textContent = gravScale.toFixed(1) + 'x';
      if (droneDensitySlider) droneDensitySlider.value = maxDrones;
      if (droneCountBadge) droneCountBadge.textContent = `${maxDrones} DRONES`;
    });
  });

  if (btnSki) {
    const startSki = (e) => { e.preventDefault(); initAudio(); isSkiing = true; btnSki.classList.add('active'); };
    const stopSki = () => { isSkiing = false; btnSki.classList.remove('active'); };
    btnSki.addEventListener('mousedown', startSki);
    window.addEventListener('mouseup', stopSki);
    btnSki.addEventListener('touchstart', startSki);
    window.addEventListener('touchend', stopSki);
  }

  if (btnJet) {
    const startJet = (e) => { e.preventDefault(); initAudio(); isJetting = true; btnJet.classList.add('active'); };
    const stopJet = () => { isJetting = false; btnJet.classList.remove('active'); };
    btnJet.addEventListener('mousedown', startJet);
    window.addEventListener('mouseup', stopJet);
    btnJet.addEventListener('touchstart', startJet);
    window.addEventListener('touchend', stopJet);
  }

  if (btnShoot) {
    btnShoot.addEventListener('click', (e) => {
      e.preventDefault();
      firePulseRifle(player.worldX + 400, player.worldY - 50);
    });
  }

  if (btnReset) {
    btnReset.addEventListener('click', () => {
      initAudio();
      resetPlayer();
    });
  }

  function resetPlayer() {
    player.worldX = 100;
    player.worldY = 100;
    player.vx = 20;
    player.vy = 0;
    player.energy = 100;
    player.heat = 0;
    player.trail = [];
    shockwaves.length = 0;
    screenShake = 0;
  }

  window.addEventListener('keydown', (e) => {
    initAudio();
    if (e.code === 'ShiftLeft' || e.code === 'ShiftRight') {
      isSkiing = true;
      btnSki?.classList.add('active');
    }
    if (e.code === 'Space') {
      e.preventDefault();
      isJetting = true;
      btnJet?.classList.add('active');
    }
    if (e.code === 'KeyA' || e.code === 'ArrowLeft') airTilt = -1;
    if (e.code === 'KeyD' || e.code === 'ArrowRight') airTilt = 1;
    if (e.code === 'KeyR') resetPlayer();
  });

  window.addEventListener('keyup', (e) => {
    if (e.code === 'ShiftLeft' || e.code === 'ShiftRight') {
      isSkiing = false;
      btnSki?.classList.remove('active');
    }
    if (e.code === 'Space') {
      isJetting = false;
      btnJet?.classList.remove('active');
    }
    if ((e.code === 'KeyA' || e.code === 'ArrowLeft') && airTilt === -1) airTilt = 0;
    if ((e.code === 'KeyD' || e.code === 'ArrowRight') && airTilt === 1) airTilt = 0;
  });

  canvas.addEventListener('mousedown', (e) => {
    initAudio();
    const rect = canvas.getBoundingClientRect();
    const targetX = (e.clientX - rect.left) + cameraX;
    const targetY = (e.clientY - rect.top) + cameraY;
    firePulseRifle(targetX, targetY);
  });

  function firePulseRifle(targetX, targetY) {
    if (player.heat > 90) return;

    player.heat = Math.min(100, player.heat + 18);
    playLaserSfx();

    const originX = player.worldX + 5;
    const originY = player.worldY - 3;
    const dx = targetX - originX;
    const dy = targetY - originY;
    const angle = Math.atan2(dy, dx);
    const maxDist = 700;

    let hitX = originX + Math.cos(angle) * maxDist;
    let hitY = originY + Math.sin(angle) * maxDist;
    let hitSomething = false;

    for (let i = drones.length - 1; i >= 0; i--) {
      const d = drones[i];
      const dDist = Math.hypot(d.x - originX, d.y - originY);
      if (dDist < maxDist) {
        const projectedDist = ((d.x - originX) * Math.cos(angle) + (d.y - originY) * Math.sin(angle));
        if (projectedDist > 0 && projectedDist < maxDist) {
          const perpX = originX + Math.cos(angle) * projectedDist;
          const perpY = originY + Math.sin(angle) * projectedDist;
          if (Math.hypot(d.x - perpX, d.y - perpY) < 26) {
            hitX = d.x;
            hitY = d.y;
            hitSomething = true;
            d.hp -= 25;

            for (let s = 0; s < 8; s++) {
              particles.push({
                x: d.x,
                y: d.y,
                vx: (Math.random() - 0.5) * 12,
                vy: (Math.random() - 0.5) * 12,
                color: '#00f0ff',
                alpha: 1.0,
                radius: Math.random() * 3 + 1.5
              });
            }

            if (d.hp <= 0) {
              playExplosionSfx();
              screenShake = Math.max(screenShake, 10);

              for (let c = 0; c < 3; c++) {
                worldCores.push({
                  x: d.x + (Math.random() - 0.5) * 20,
                  y: d.y + (Math.random() - 0.5) * 20,
                  vx: (Math.random() - 0.5) * 8,
                  vy: -Math.random() * 6 - 2
                });
              }

              for (let p = 0; p < 25; p++) {
                particles.push({
                  x: d.x,
                  y: d.y,
                  vx: (Math.random() - 0.5) * 18,
                  vy: (Math.random() - 0.5) * 18,
                  color: Math.random() > 0.4 ? '#ff2a5f' : '#ffb700',
                  alpha: 1.0,
                  radius: Math.random() * 5 + 2
                });
              }

              drones.splice(i, 1);
            }
            break;
          }
        }
      }
    }

    if (!hitSomething) {
      crystals.forEach(c => {
        if (c.active && Math.hypot(c.x - hitX, c.y - hitY) < 35) {
          c.active = false;
          playCollectSfx();
          harvestedCores += 2;
          if (hudScore) hudScore.textContent = `${harvestedCores} ⬡`;
          for (let p = 0; p < 12; p++) {
            particles.push({
              x: c.x,
              y: c.y,
              vx: (Math.random() - 0.5) * 10,
              vy: (Math.random() - 0.5) * 10,
              color: '#00f0ff',
              alpha: 1.0,
              radius: Math.random() * 3 + 2
            });
          }
        }
      });
    }

    pulseBeams.push({
      x1: originX,
      y1: originY,
      x2: hitX,
      y2: hitY,
      alpha: 1.0
    });
  }

  let lastTime = performance.now();

  function update() {
    const now = performance.now();
    const dt = Math.min((now - lastTime) / 1000, 0.04);
    lastTime = now;

    ensureWorldGen(player.worldX);

    player.heat = Math.max(0, player.heat - 32 * dt);
    if (hudHeat) hudHeat.style.width = `${player.heat}%`;

    const groundY = getTerrainHeight(player.worldX);
    const slope = getTerrainSlope(player.worldX);
    const currentSpeedKph = Math.hypot(player.vx, player.vy) * 2.2;

    const gravity = 580 * gravScale;
    player.vy += gravity * dt;

    if (isJetting && player.energy > 0) {
      const lift = 1050 * jetTuning;
      const fwd = 260 * jetTuning;
      player.vy -= lift * dt;
      player.vx += (fwd + airTilt * 120) * dt;
      player.energy = Math.max(0, player.energy - 38 * dt);

      for (let i = 0; i < 3; i++) {
        particles.push({
          x: player.worldX - 7,
          y: player.worldY + 3,
          vx: -player.vx * 0.2 + (Math.random() - 0.7) * 4,
          vy: Math.random() * 5 + 3,
          color: Math.random() > 0.3 ? '#00f0ff' : '#0088ff',
          alpha: 1.0,
          radius: Math.random() * 3.5 + 1.5
        });
      }
    } else {
      player.energy = Math.min(player.maxEnergy, player.energy + 24 * dt);
    }

    if (!player.onGround && airTilt !== 0) {
      player.vx += airTilt * 60 * dt;
    }

    if (player.worldY >= groundY - 6) {
      player.worldY = groundY - 6;
      player.onGround = true;

      const angle = Math.atan(slope);
      const downhillForce = Math.sin(angle) * 880;

      if (isSkiing) {
        player.vx += downhillForce * dt * 1.6;
        player.vx -= player.vx * 0.03 * dt;

        if (Math.abs(player.vx) > 20) {
          particles.push({
            x: player.worldX + (Math.random() - 0.5) * 8,
            y: player.worldY + 5,
            vx: -player.vx * 0.15 + (Math.random() - 0.5) * 4,
            vy: (Math.random() - 0.8) * 3,
            color: '#00f0ff',
            alpha: 0.9,
            radius: Math.random() * 2 + 1
          });
        }
      } else {
        player.vx -= player.vx * 3.2 * dt;
        if (player.vx < 4) player.vx = 4;
      }

      player.vy = player.vx * Math.sin(angle);
    } else {
      player.onGround = false;
      player.vx -= player.vx * 0.02 * dt;
    }

    player.worldX += player.vx * dt * 8;
    player.worldY += player.vy * dt;

    player.trail.push({ x: player.worldX, y: player.worldY });
    if (player.trail.length > 28) player.trail.shift();

    if (currentSpeedKph >= 80 && (now - lastMachTrigger > 2000)) {
      lastMachTrigger = now;
      playSonicBoomSfx();
      screenShake = 12;
      shockwaves.push({
        x: player.worldX,
        y: player.worldY,
        radius: 10,
        maxRadius: 160,
        alpha: 1.0
      });
    }

    shrines.forEach(s => {
      s.pulse += dt * 3;
      if (Math.abs(player.worldX - s.x) < 40 && Math.abs(player.worldY - s.y) < 140) {
        playShrineBoostSfx();
        player.vx += 35;
        player.energy = 100;
        screenShake = 14;
        shockwaves.push({
          x: s.x,
          y: s.y,
          radius: 20,
          maxRadius: 220,
          alpha: 1.0
        });
      }
    });

    for (let i = worldCores.length - 1; i >= 0; i--) {
      const c = worldCores[i];
      c.vy += 400 * dt;
      c.x += c.vx * dt * 8;
      c.y += c.vy * dt;
      
      const ground = getTerrainHeight(c.x);
      if (c.y > ground - 4) {
        c.y = ground - 4;
        c.vy = -c.vy * 0.4;
        c.vx *= 0.8;
      }

      const dist = Math.hypot(player.worldX - c.x, player.worldY - c.y);
      if (dist < 120) {
        c.x += (player.worldX - c.x) * 8 * dt;
        c.y += (player.worldY - c.y) * 8 * dt;
      }
      if (dist < 28) {
        playCollectSfx();
        harvestedCores += 1;
        if (hudScore) hudScore.textContent = `${harvestedCores} ⬡`;
        worldCores.splice(i, 1);
      }
    }

    drones.forEach(d => {
      d.bobPhase += dt * 2.5;
      d.y = d.baseY + Math.sin(d.bobPhase) * 22;
      
      if (d.x < player.worldX - 100) d.x += 45 * dt;
      else if (d.x > player.worldX + 500) d.x -= 45 * dt;

      d.shootTimer -= dt;
      if (d.shootTimer <= 0 && Math.abs(player.worldX - d.x) < 550) {
        d.shootTimer = Math.random() * 2.5 + 1.2;
        droneLasers.push({
          x: d.x,
          y: d.y,
          vx: (player.worldX - d.x) * 1.5,
          vy: (player.worldY - d.y) * 1.5,
          alpha: 1.0
        });
      }
    });

    for (let i = droneLasers.length - 1; i >= 0; i--) {
      const l = droneLasers[i];
      l.x += l.vx * dt;
      l.y += l.vy * dt;
      l.alpha -= 0.6 * dt;
      if (l.alpha <= 0) droneLasers.splice(i, 1);
    }

    for (let i = shockwaves.length - 1; i >= 0; i--) {
      const sw = shockwaves[i];
      sw.radius += 350 * dt;
      sw.alpha -= 1.8 * dt;
      if (sw.alpha <= 0 || sw.radius >= sw.maxRadius) {
        shockwaves.splice(i, 1);
      }
    }

    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.x += p.vx * dt * 10;
      p.y += p.vy * dt * 10;
      p.alpha -= 1.5 * dt;
      if (p.alpha <= 0) particles.splice(i, 1);
    }

    for (let i = pulseBeams.length - 1; i >= 0; i--) {
      pulseBeams[i].alpha -= 8 * dt;
      if (pulseBeams[i].alpha <= 0) pulseBeams.splice(i, 1);
    }

    const leadX = player.vx * 7;
    const targetCamX = player.worldX - canvas.width * 0.32 + leadX;
    const targetCamY = player.worldY - canvas.height * 0.55;
    cameraX += (targetCamX - cameraX) * 8 * dt;
    cameraY += (targetCamY - cameraY) * 6 * dt;

    if (screenShake > 0) {
      screenShake -= 25 * dt;
      if (screenShake < 0) screenShake = 0;
    }

    render();

    if (hudSpeed) hudSpeed.textContent = `${currentSpeedKph.toFixed(1)} KPH`;
    if (hudEnergy) hudEnergy.style.width = `${(player.energy / player.maxEnergy) * 100}%`;

    if (hudState) {
      if (currentSpeedKph > 115) {
        hudState.textContent = '⚡ LUDICROUS';
        hudState.style.color = '#ff2a5f';
      } else if (currentSpeedKph > 75) {
        hudState.textContent = 'MACH';
        hudState.style.color = '#00f0ff';
      } else if (currentSpeedKph > 35) {
        hudState.textContent = 'FAST';
        hudState.style.color = '#ffb700';
      } else {
        hudState.textContent = 'CRUISING';
        hudState.style.color = '#8b9bb4';
      }
    }

    requestAnimationFrame(update);
  }

  function render() {
    ctx.save();

    if (screenShake > 0) {
      const shakeX = (Math.random() - 0.5) * screenShake;
      const shakeY = (Math.random() - 0.5) * screenShake;
      ctx.translate(shakeX, shakeY);
    }

    ctx.clearRect(0, 0, canvas.width, canvas.height);

    const skyGrad = ctx.createLinearGradient(0, 0, 0, canvas.height);
    skyGrad.addColorStop(0, '#020409');
    skyGrad.addColorStop(0.6, '#060c18');
    skyGrad.addColorStop(1, '#0c162c');
    ctx.fillStyle = skyGrad;
    ctx.fillRect(0, 0, canvas.width, canvas.height);

    ctx.fillStyle = '#081020';
    ctx.beginPath();
    ctx.moveTo(0, canvas.height);
    for (let x = 0; x <= canvas.width + 20; x += 15) {
      const worldBackX = (x + cameraX * 0.25);
      const bgY = canvas.height * 0.5 + Math.sin(worldBackX * 0.002) * 55 + Math.cos(worldBackX * 0.005) * 25;
      ctx.lineTo(x, bgY - cameraY * 0.2);
    }
    ctx.lineTo(canvas.width, canvas.height);
    ctx.closePath();
    ctx.fill();

    ctx.save();
    ctx.translate(-cameraX, -cameraY);

    shrines.forEach(s => {
      ctx.fillStyle = '#0d1828';
      ctx.strokeStyle = '#00f0ff';
      ctx.lineWidth = 2;
      ctx.fillRect(s.x - 14, s.y, 28, 60);
      ctx.strokeRect(s.x - 14, s.y, 28, 60);

      const beamGrad = ctx.createLinearGradient(s.x, s.y, s.x, s.y - 450);
      beamGrad.addColorStop(0, 'rgba(0, 240, 255, 0.6)');
      beamGrad.addColorStop(1, 'rgba(0, 240, 255, 0.0)');
      ctx.fillStyle = beamGrad;
      ctx.fillRect(s.x - 8, s.y - 450, 16, 450);
    });

    ctx.beginPath();
    const startX = Math.floor(cameraX - 50);
    const endX = Math.ceil(cameraX + canvas.width + 50);

    ctx.moveTo(startX, canvas.height + cameraY + 200);
    for (let x = startX; x <= endX; x += 8) {
      ctx.lineTo(x, getTerrainHeight(x));
    }
    ctx.lineTo(endX, canvas.height + cameraY + 200);
    ctx.closePath();

    const terrainGrad = ctx.createLinearGradient(0, cameraY, 0, cameraY + canvas.height);
    terrainGrad.addColorStop(0, '#0c1422');
    terrainGrad.addColorStop(1, '#04070d');
    ctx.fillStyle = terrainGrad;
    ctx.fill();

    ctx.beginPath();
    for (let x = startX; x <= endX; x += 8) {
      if (x === startX) ctx.moveTo(x, getTerrainHeight(x));
      else ctx.lineTo(x, getTerrainHeight(x));
    }
    ctx.strokeStyle = '#00f0ff';
    ctx.lineWidth = 2.5;
    ctx.stroke();

    crystals.forEach(c => {
      if (!c.active) return;
      ctx.fillStyle = '#00f0ff';
      ctx.shadowColor = '#00f0ff';
      ctx.shadowBlur = 12;
      ctx.beginPath();
      ctx.moveTo(c.x, c.y - c.size);
      ctx.lineTo(c.x + c.size * 0.5, c.y);
      ctx.lineTo(c.x, c.y + c.size * 0.4);
      ctx.lineTo(c.x - c.size * 0.5, c.y);
      ctx.closePath();
      ctx.fill();
      ctx.shadowBlur = 0;
    });

    worldCores.forEach(c => {
      ctx.fillStyle = '#ffb700';
      ctx.shadowColor = '#ffb700';
      ctx.shadowBlur = 10;
      ctx.beginPath();
      ctx.arc(c.x, c.y, 5, 0, Math.PI * 2);
      ctx.fill();
      ctx.shadowBlur = 0;
    });

    shockwaves.forEach(sw => {
      ctx.strokeStyle = `rgba(0, 240, 255, ${sw.alpha})`;
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(sw.x, sw.y, sw.radius, 0, Math.PI * 2);
      ctx.stroke();
    });

    particles.forEach(p => {
      ctx.fillStyle = p.color;
      ctx.globalAlpha = Math.max(0, p.alpha);
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.radius, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalAlpha = 1.0;
    });

    pulseBeams.forEach(b => {
      ctx.strokeStyle = `rgba(0, 240, 255, ${b.alpha})`;
      ctx.lineWidth = 3.5;
      ctx.beginPath();
      ctx.moveTo(b.x1, b.y1);
      ctx.lineTo(b.x2, b.y2);
      ctx.stroke();

      ctx.strokeStyle = `rgba(255, 255, 255, ${b.alpha})`;
      ctx.lineWidth = 1.5;
      ctx.stroke();
    });

    droneLasers.forEach(l => {
      ctx.strokeStyle = `rgba(255, 42, 95, ${l.alpha})`;
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.moveTo(l.x, l.y);
      ctx.lineTo(l.x + l.vx * 0.08, l.y + l.vy * 0.08);
      ctx.stroke();
    });

    drones.forEach(d => {
      ctx.save();
      ctx.translate(d.x, d.y);

      ctx.fillStyle = '#101624';
      ctx.strokeStyle = '#ff2a5f';
      ctx.lineWidth = 2;
      ctx.fillRect(-14, -8, 28, 16);
      ctx.strokeRect(-14, -8, 28, 16);

      ctx.fillStyle = '#ff2a5f';
      ctx.fillRect(-20, -12, 10, 3);
      ctx.fillRect(10, -12, 10, 3);

      ctx.fillStyle = '#ff2a5f';
      ctx.shadowColor = '#ff2a5f';
      ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.arc(0, 0, 4, 0, Math.PI * 2);
      ctx.fill();
      ctx.shadowBlur = 0;

      ctx.fillStyle = 'rgba(0,0,0,0.6)';
      ctx.fillRect(-14, -18, 28, 4);
      ctx.fillStyle = '#ff2a5f';
      ctx.fillRect(-14, -18, (d.hp / d.maxHp) * 28, 4);

      ctx.restore();
    });

    if (player.trail.length > 1) {
      ctx.beginPath();
      for (let i = 0; i < player.trail.length; i++) {
        const pt = player.trail[i];
        if (i === 0) ctx.moveTo(pt.x, pt.y);
        else ctx.lineTo(pt.x, pt.y);
      }
      ctx.strokeStyle = isSkiing ? '#00f0ff' : 'rgba(0, 240, 255, 0.4)';
      ctx.lineWidth = isSkiing ? 3.5 : 2;
      ctx.stroke();
    }

    ctx.save();
    ctx.translate(player.worldX, player.worldY);

    if (isJetting) {
      ctx.shadowColor = '#00f0ff';
      ctx.shadowBlur = 18;
    }

    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.arc(0, -6, 4.5, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = '#00f0ff';
    ctx.fillRect(-3, -2, 6, 7);

    ctx.fillStyle = '#0088ff';
    ctx.fillRect(-6, -3, 3, 6);

    ctx.strokeStyle = '#00f0ff';
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.moveTo(-9, 7);
    ctx.lineTo(10, 7);
    ctx.stroke();

    ctx.restore();
    ctx.restore();

    const speed = Math.hypot(player.vx, player.vy) * 2.2;
    if (speed > 70) {
      const lineCount = Math.floor((speed - 70) * 0.4);
      ctx.strokeStyle = 'rgba(0, 240, 255, 0.25)';
      ctx.lineWidth = 1.5;
      for (let i = 0; i < lineCount; i++) {
        const lx = Math.random() * canvas.width;
        const ly = Math.random() * canvas.height;
        ctx.beginPath();
        ctx.moveTo(lx, ly);
        ctx.lineTo(lx - Math.random() * 60 - 20, ly);
        ctx.stroke();
      }
    }
  }

  requestAnimationFrame(update);
}

