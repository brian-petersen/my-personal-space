import CodeMirror from '../vendor/codemirror/lib/codemirror.js'

import '../vendor/codemirror/lib/codemirror.css'
import '../vendor/codemirror/theme/neo.css'
import '../vendor/codemirror/addon/dialog/dialog.css'

import '../vendor/codemirror/addon/search/searchcursor.js'
import '../vendor/codemirror/addon/dialog/dialog.js'
import '../vendor/codemirror/addon/edit/matchbrackets.js'
import '../vendor/codemirror/mode/meta.js'
import '../vendor/codemirror/mode/xml/xml.js'
import '../vendor/codemirror/mode/markdown/markdown.js'
import '../vendor/codemirror/addon/edit/continuelist.js'
import '../vendor/codemirror/addon/selection/active-line.js'
import '../vendor/codemirror/keymap/vim.js'

const VIM_PREFERENCE_KEY = 'musings:vim'
const AUTOSAVE_INTERVAL_MS = 30_000

function readVimPreference() {
  try {
    return window.localStorage.getItem(VIM_PREFERENCE_KEY) !== 'off'
  } catch {
    return true
  }
}

function writeVimPreference(enabled) {
  try {
    window.localStorage.setItem(VIM_PREFERENCE_KEY, enabled ? 'on' : 'off')
  } catch {
    // Private browsing or blocked storage: the preference just won't persist.
  }
}

function formatTime(value) {
  const date = value ? new Date(value) : new Date()

  if (Number.isNaN(date.getTime())) {
    return 'just now'
  }

  return date.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' })
}

function initEditor() {
  const textarea = document.querySelector('[data-editor="markdown"]')

  if (!textarea) {
    return
  }

  const form = textarea.closest('form')
  const titleInput = form && form.querySelector('input[name="musing[title]"]')
  const vimToggle = document.getElementById('vim-toggle')
  const modeLabel = document.querySelector('[data-editor-mode]')
  const wordsLabel = document.querySelector('[data-editor-words]')
  const statusLabel = document.querySelector('[data-editor-status]')
  const autosaveUrl = textarea.dataset.autosaveUrl
  const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content

  const vimEnabled = readVimPreference()

  if (vimToggle) {
    vimToggle.checked = vimEnabled
  }

  const editor = CodeMirror.fromTextArea(textarea, {
    mode: 'markdown',
    theme: 'neo',
    lineNumbers: true,
    lineWrapping: true,
    viewportMargin: Infinity,
    indentUnit: 2,
    tabSize: 2,
    keyMap: vimEnabled ? 'vim' : 'default',
    spellcheck: true,
    autocorrect: false
  })

  let dirty = false

  function setStatus(message) {
    if (statusLabel) {
      statusLabel.textContent = message
    }
  }

  function updateWordCount() {
    if (!wordsLabel) {
      return
    }

    const text = editor.getValue().trim()
    wordsLabel.textContent = text ? text.split(/\s+/).length : '0'
  }

  function showMode(mode) {
    if (!modeLabel) {
      return
    }

    if (vimToggle && !vimToggle.checked) {
      modeLabel.hidden = true
      modeLabel.textContent = ''
      return
    }

    modeLabel.hidden = false
    modeLabel.textContent = (mode || 'normal').toUpperCase()
  }

  function submitForm() {
    if (!form) {
      return
    }

    if (typeof form.requestSubmit === 'function') {
      form.requestSubmit()
    } else {
      form.submit()
    }
  }

  editor.on('change', () => {
    dirty = true
    updateWordCount()
  })

  editor.on('vim-mode-change', (event) => {
    showMode(event.mode)
  })

  if (titleInput) {
    titleInput.addEventListener('input', () => {
      dirty = true
    })
  }

  if (vimToggle) {
    vimToggle.addEventListener('change', () => {
      const enabled = vimToggle.checked
      writeVimPreference(enabled)
      editor.setOption('keyMap', enabled ? 'vim' : 'default')
      showMode('normal')
    })

    showMode('normal')
  }

  let saving = false

  async function autosave({ force = false } = {}) {
    if (!autosaveUrl || !csrfToken || saving || (!dirty && !force)) {
      return
    }

    saving = true
    dirty = false
    setStatus('Saving…')

    const body = new URLSearchParams({
      'musing[title]': titleInput ? titleInput.value : '',
      'musing[body]': editor.getValue(),
      _csrf_token: csrfToken
    })

    try {
      const response = await fetch(autosaveUrl, {
        method: 'POST',
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/x-www-form-urlencoded'
        },
        body,
        credentials: 'same-origin'
      })

      if (response.ok) {
        const data = await response.json().catch(() => ({}))
        setStatus(`Saved ${formatTime(data.saved_at)}`)
      } else if (response.status === 409) {
        // Published musings are only saved explicitly.
        setStatus('')
      } else {
        dirty = true
        setStatus('Autosave failed')
      }
    } catch {
      dirty = true
      setStatus('Autosave failed')
    } finally {
      saving = false
    }
  }

  // The autosave endpoint only persists the title and body of drafts. Fall back
  // to a full form submit when the slug or status has been edited.
  function canAutosave() {
    if (!autosaveUrl || !form) {
      return false
    }

    const metadataInputs = [
      form.querySelector('input[name="musing[slug]"]'),
      form.querySelector('select[name="musing[status]"]')
    ]

    return metadataInputs.every((input) => !input || input.value === input.defaultValue)
  }

  function save() {
    if (canAutosave()) {
      autosave({ force: true })
    } else {
      submitForm()
    }
  }

  // vim's `:w` calls CodeMirror.commands.save when it exists.
  CodeMirror.commands.save = save

  if (autosaveUrl) {
    window.setInterval(() => autosave(), AUTOSAVE_INTERVAL_MS)
  }

  document.addEventListener('keydown', (event) => {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 's') {
      event.preventDefault()
      save()
    }
  })

  updateWordCount()
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', initEditor)
} else {
  initEditor()
}
