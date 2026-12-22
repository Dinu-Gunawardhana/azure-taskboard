const list = document.getElementById('list');
const counts = document.getElementById('counts');

async function loadInfo() {
  const status = document.getElementById('status');
  try {
    const info = await (await fetch('/api/info')).json();
    document.getElementById('env').textContent = info.environment;
    document.getElementById('version').textContent = info.version.slice(0, 12);
    document.getElementById('host').textContent = info.hostname;
    document.getElementById('uptime').textContent = formatUptime(info.uptimeSeconds);
    status.className = 'status ok';
    document.getElementById('status-text').textContent = 'Healthy';
  } catch {
    status.className = 'status bad';
    document.getElementById('status-text').textContent = 'Unreachable';
  }
}

function formatUptime(s) {
  if (s < 60) return `${s}s`;
  if (s < 3600) return `${Math.floor(s / 60)}m ${s % 60}s`;
  return `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m`;
}

async function loadTasks() {
  const tasks = await (await fetch('/api/tasks')).json();
  list.innerHTML = '';
  for (const task of tasks) {
    const li = document.createElement('li');
    if (task.done) li.className = 'done';

    const box = document.createElement('input');
    box.type = 'checkbox';
    box.checked = task.done;
    box.onchange = async () => { await fetch(`/api/tasks/${task.id}`, { method: 'PATCH' }); loadTasks(); };

    const text = document.createElement('span');
    text.textContent = task.title;

    const del = document.createElement('button');
    del.textContent = '✕';
    del.title = 'Delete';
    del.onclick = async () => { await fetch(`/api/tasks/${task.id}`, { method: 'DELETE' }); loadTasks(); };

    li.append(box, text, del);
    list.append(li);
  }
  const done = tasks.filter((t) => t.done).length;
  counts.textContent = `${tasks.length} tasks · ${done} done`;
}

document.getElementById('form').onsubmit = async (e) => {
  e.preventDefault();
  const input = document.getElementById('title');
  const title = input.value.trim();
  if (!title) return;
  const res = await fetch('/api/tasks', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ title }),
  });
  if (!res.ok) {
    const { error } = await res.json().catch(() => ({}));
    counts.textContent = error || 'Could not add task';
    return;
  }
  input.value = '';
  loadTasks();
};

loadInfo();
loadTasks();
setInterval(loadInfo, 5000);
