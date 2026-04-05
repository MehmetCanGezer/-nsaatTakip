// Data Management
let store = {
    projects: [],
    activities: []
};

// Initialize App
document.addEventListener('DOMContentLoaded', () => {
    loadData();
    initIcons();
    initCharts();
    setupEventListeners();
    updateDashboardUI();
});

// Persistence
function loadData() {
    const saved = localStorage.getItem('insaat_takip_data');
    if (saved) {
        store = JSON.parse(saved);
        // Date strings to Date objects if needed (though we mostly use strings for simplicity here)
    } else {
        // Initial Dummy Data
        store.projects = [
            { id: '1', name: 'Vadi İstanbul Villaları', status: 'Devam Ediyor', startDate: '2024-01-15', income: 1500000, expense: 800000, profit: 700000 },
            { id: '2', name: 'Bahçeşehir Konut projesi', status: 'Planlama', startDate: '2024-03-01', income: 0, expense: 50000, profit: -50000 }
        ];
        saveData();
    }
}

function saveData() {
    localStorage.setItem('insaat_takip_data', JSON.stringify(store));
}

// Icons
function initIcons() {
    lucide.createIcons();
}

// Charts
let mainChart;
function initCharts() {
    const ctx = document.getElementById('mainChart').getContext('2d');
    mainChart = new Chart(ctx, {
        type: 'line',
        data: {
            labels: ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran'],
            datasets: [{
                label: 'Projelerin Finansal Durumu (Kar/Zarar)',
                data: store.projects.map(p => p.profit),
                borderColor: '#2563EB',
                backgroundColor: 'rgba(37, 99, 235, 0.1)',
                tension: 0.4,
                fill: true,
                borderWidth: 3,
                pointRadius: 5,
                pointBackgroundColor: '#2563EB'
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: { display: false }
            },
            scales: {
                y: { grid: { color: 'rgba(255, 255, 255, 0.05)' }, ticks: { color: '#94A3B8' } },
                x: { grid: { display: false }, ticks: { color: '#94A3B8' } }
            }
        }
    });
}

// Dashboard Logic
function updateDashboardUI() {
    let totals = { income: 0, expense: 0, profit: 0, worker: 0 };
    store.projects.forEach(p => {
        totals.income += p.income || 0;
        totals.expense += p.expense || 0;
        totals.profit += p.profit || 0;
    });

    document.getElementById('total-income').innerText = formatCurrency(totals.income);
    document.getElementById('total-expense').innerText = formatCurrency(totals.expense);
    document.getElementById('net-profit').innerText = formatCurrency(totals.profit);
    document.getElementById('worker-dept').innerText = formatCurrency(totals.worker); // Placeholder

    // Update Activities
    const actContainer = document.getElementById('recent-activities-list');
    if (store.activities.length > 0) {
        actContainer.innerHTML = store.activities.slice(-5).map(act => `
            <div style="display: flex; align-items: center; gap: 12px; margin-bottom: 12px; padding: 10px; background: rgba(255,255,255,0.03); border-radius: 8px;">
                <div class="status-pill status-${act.type === 'income' ? 'success' : 'danger'}" style="padding: 6px;"><i data-lucide="${act.type === 'income' ? 'arrow-up-right' : 'arrow-down-left'}" style="width: 14px; height: 14px;"></i></div>
                <div>
                    <div style="font-weight: 600; font-size: 0.9rem;">${act.name}</div>
                    <div style="color: var(--text-secondary); font-size: 0.75rem;">${act.project} • ${act.date}</div>
                </div>
                <div style="margin-left: auto; font-weight: 700; color: ${act.type === 'income' ? 'var(--success)' : 'var(--danger)'}">
                    ${act.type === 'income' ? '+' : '-'}${formatCurrency(act.total)}
                </div>
            </div>
        `).join('');
        initIcons();
    }
}

// Routing Simulation
function switchSection(section) {
    document.querySelectorAll('section').forEach(s => s.classList.add('hidden'));
    document.querySelectorAll('.nav-link').forEach(l => l.classList.remove('active'));
    
    document.querySelector(`.nav-link[data-section="${section}"]`).classList.add('active');
    
    const pageTitle = document.getElementById('page-title');
    const pageSubtitle = document.getElementById('page-subtitle');

    switch(section) {
        case 'dashboard':
            document.getElementById('dashboard-section').classList.remove('hidden');
            pageTitle.innerText = "Genel Bakış";
            pageSubtitle.innerText = "İnşaat projelerinizin finansal durumu ve ilerlemesi.";
            updateDashboardUI();
            break;
        case 'projects':
            document.getElementById('projects-section').classList.remove('hidden');
            pageTitle.innerText = "Projeler";
            pageSubtitle.innerText = "Kayıtlı tüm şantiyeler ve projeler.";
            renderProjects();
            break;
        case 'income':
        case 'expenses':
        case 'workers':
            document.getElementById('list-section').classList.remove('hidden');
            pageTitle.innerText = section === 'income' ? "Gelirler" : (section === 'expenses' ? "Giderler" : "İşçi Ödemeleri");
            pageSubtitle.innerText = "Finansal kayıtların detaylı listesi.";
            renderList(section);
            break;
    }
}

// Render Functions
function renderProjects() {
    const tbody = document.getElementById('projects-table-body');
    tbody.innerHTML = store.projects.map(p => `
        <tr>
            <td style="font-weight: 600;">${p.name}</td>
            <td><span class="status-pill ${p.status === 'Tamamlandı' ? 'status-success' : 'status-warning'}">${p.status}</span></td>
            <td>${p.startDate}</td>
            <td class="text-success">${formatCurrency(p.income)}</td>
            <td class="text-danger">${formatCurrency(p.expense)}</td>
            <td style="font-weight: 700;">${formatCurrency(p.profit)}</td>
            <td style="text-align: right;">
                <button class="btn-icon" onclick="deleteProject('${p.id}')"><i data-lucide="trash-2"></i></button>
            </td>
        </tr>
    `).join('');
    initIcons();
}

function renderList(type) {
    const head = document.getElementById('list-table-head');
    const body = document.getElementById('list-table-body');
    const title = document.getElementById('list-section-title');

    title.innerText = type === 'income' ? "Gelir Kayıtları" : (type === 'expenses' ? "Gider Kayıtları" : "İşçi Ödemeleri");

    head.innerHTML = `
        <th>Açıklama</th>
        <th>Proje</th>
        <th>Tutar</th>
        <th>Tarih</th>
        <th>Kategori/Görev</th>
        <th style="text-align: right;">İşlem</th>
    `;

    const items = store.activities.filter(a => a.type === type);
    body.innerHTML = items.length ? items.map(a => `
        <tr>
            <td>${a.name}</td>
            <td>${a.project}</td>
            <td class="${a.type === 'income' ? 'text-success' : 'text-danger'}">${formatCurrency(a.total)}</td>
            <td>${a.date}</td>
            <td>${a.category}</td>
            <td style="text-align: right;">
                <button class="btn-icon"><i data-lucide="more-horizontal"></i></button>
            </td>
        </tr>
    `).join('') : `<tr><td colspan="6" style="text-align: center; padding: 3rem; color: var(--text-secondary);">Kayıt bulunamadı.</td></tr>`;
    
    initIcons();
}

// Modal Management
function openModal(id) {
    document.getElementById(id).classList.add('active');
}

function closeModal(id) {
    document.getElementById(id).classList.remove('active');
}

// Event Listeners
function setupEventListeners() {
    // Nav Links
    document.querySelectorAll('.nav-link').forEach(link => {
        link.addEventListener('click', (e) => {
            e.preventDefault();
            const section = link.getAttribute('data-section');
            if (section) switchSection(section);
        });
    });

    // Add Main Button
    document.getElementById('btn-add-main').addEventListener('click', () => {
        const activeSection = document.querySelector('.nav-link.active').getAttribute('data-section');
        if (activeSection === 'projects') {
            openModal('modal-project');
        } else {
            setupTransactionModal(activeSection);
            openModal('modal-transaction');
        }
    });

    // Project Form
    document.getElementById('form-project').addEventListener('submit', (e) => {
        e.preventDefault();
        const p = {
            id: Date.now().toString(),
            name: document.getElementById('project-name').value,
            status: document.getElementById('project-status').value,
            startDate: document.getElementById('project-start-date').value || new Date().toISOString().split('T')[0],
            income: 0,
            expense: 0,
            profit: 0
        };
        store.projects.push(p);
        saveData();
        closeModal('modal-project');
        renderProjects();
        alert('Proje başarıyla eklendi!');
    });

    // Transaction Form
    document.getElementById('form-transaction').addEventListener('submit', (e) => {
        e.preventDefault();
        const type = document.getElementById('trans-type').value;
        const projectName = document.getElementById('trans-project').value;
        const total = parseFloat(document.getElementById('trans-amount').value) * parseFloat(document.getElementById('trans-price').value);
        
        const act = {
            id: Date.now().toString(),
            type: type === 'workers' ? 'expenses' : type, // Workers are expenses
            name: document.getElementById('trans-desc').value,
            project: projectName,
            total: total,
            date: document.getElementById('trans-date').value || new Date().toISOString().split('T')[0],
            category: document.getElementById('trans-category').value
        };

        store.activities.push(act);
        
        // Update project stats
        const proj = store.projects.find(p => p.name === projectName);
        if (proj) {
            if (type === 'income') proj.income += total;
            else if (type === 'expenses' || type === 'workers') proj.expense += total;
            proj.profit = proj.income - proj.expense;
        }

        saveData();
        closeModal('modal-transaction');
        alert('Kayıt başarıyla eklendi!');
        switchSection(type === 'workers' ? 'workers' : type);
    });
}

function setupTransactionModal(type) {
    const title = document.getElementById('transaction-modal-title');
    const labelName = document.getElementById('label-name');
    const labelAmount = document.getElementById('label-amount');
    const labelPrice = document.getElementById('label-price');
    const projectSelect = document.getElementById('trans-project');
    
    document.getElementById('trans-type').value = type;
    projectSelect.innerHTML = store.projects.map(p => `<option value="${p.name}">${p.name}</option>`).join('');

    if (type === 'workers') {
        title.innerText = "Yeni İşçi Ödemesi";
        labelName.innerText = "İşçi Ad Soyad";
        labelAmount.innerText = "Çalışılan Gün";
        labelPrice.innerText = "Günlük Yevmiye";
    } else if (type === 'income') {
        title.innerText = "Yeni Gelir Kaydı";
        labelName.innerText = "Açıklama";
        labelAmount.innerText = "Miktar";
        labelPrice.innerText = "Birim Fiyat";
    } else {
        title.innerText = "Yeni Gider Kaydı";
        labelName.innerText = "Açıklama";
        labelAmount.innerText = "Miktar";
        labelPrice.innerText = "Birim Fiyat";
    }
}

function deleteProject(id) {
    if (confirm('Bu projeyi silmek istediğinize emin misiniz? Tüm bağlı veriler kaybolacaktır.')) {
        store.projects = store.projects.filter(p => p.id !== id);
        saveData();
        renderProjects();
    }
}

// Utilities
function formatCurrency(val) {
    return new Intl.NumberFormat('tr-TR', { style: 'currency', currency: 'TRY' }).format(val);
}
