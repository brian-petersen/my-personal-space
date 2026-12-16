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
    return window.localStorage.getItem(VIM_PREFERENCE_KEY) === 'on'
  } catch {
    return false
  }
}

function writeVimPreference(enabled) {
  try {
    window.localStorage.setItem(VIM_PREFERENCE_KEY, enabled ? 'on' : 'off')
  } catch {
    // Private browsing or blocked storage: the preference just won't persist.
  }
}

function slugify(value) {
  return String(value)
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80)
    .replace(/-+$/, '')
}

function initEditor() {
  const textarea = document.querySelector('[data-editor="markdown"]')

  if (!textarea) {
    return
  }

  const form = textarea.closest('form')
  const titleInput = form && form.querySelector('input[name="musing[title]"]')
  const slugInput = form && form.querySelector('input[name="musing[slug]"]')
  const vimToggle = document.getElementById('vim-toggle')
  const modeLabel = document.querySelector('[data-editor-mode]')
  const wordsLabel = document.querySelector('[data-editor-words]')
  const publishStatus = document.querySelector('[data-editor-publish-status]')
  const slugError = document.querySelector('[data-slug-error]')
  const publishedSlugWarning = document.querySelector('[data-published-slug-warning]')
  let autosaveUrl = textarea.dataset.autosaveUrl
  const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
  let isNew = Boolean(
    form &&
      form.querySelector('input[name="_method"]')?.value.toUpperCase() === 'POST'
  )
  let slugManuallyEdited = Boolean(slugInput && slugInput.value.trim() !== '')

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
  let saving = false
  let submitting = false

  function markDirty() {
    dirty = true
  }

  function showSlugError(messages) {
    if (!slugInput || !slugError) {
      return
    }

    const text = (messages || []).join(' ')
    slugError.textContent = text
    slugError.classList.toggle('d-block', text !== '')
    slugInput.classList.toggle('is-invalid', text !== '')
  }

  function clearSlugError() {
    showSlugError([])
  }

  function updatePublishedSlugWarning() {
    if (!slugInput || !publishedSlugWarning) {
      return
    }

    const changed = slugify(slugInput.value) !== slugInput.defaultValue
    publishedSlugWarning.classList.toggle('d-none', !changed)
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

  function hasNewContent() {
    const title = titleInput ? titleInput.value.trim() : ''
    const body = editor.getValue().trim()
    return title !== '' && body !== ''
  }

  editor.on('change', () => {
    markDirty()
    updateWordCount()
  })

  editor.on('vim-mode-change', (event) => {
    showMode(event.mode)
  })

  if (titleInput) {
    titleInput.addEventListener('input', () => {
      markDirty()

      if (slugInput && !slugManuallyEdited) {
        slugInput.value = slugify(titleInput.value)
        clearSlugError()
        updatePublishedSlugWarning()
      }
    })
  }

  if (slugInput) {
    slugInput.addEventListener('input', () => {
      markDirty()
      clearSlugError()

      if (slugInput.value.trim() === '') {
        slugManuallyEdited = false
        slugInput.value = slugify(titleInput ? titleInput.value : '')
      } else {
        slugManuallyEdited = true
      }

      updatePublishedSlugWarning()
    })
  }

  updatePublishedSlugWarning()

  if (form) {
    form.addEventListener('keydown', (event) => {
      if (
        event.key === 'Enter' &&
        event.target instanceof HTMLInputElement &&
        event.target.type !== 'checkbox'
      ) {
        event.preventDefault()
      }
    })

    form.addEventListener('submit', (event) => {
      const submitter = event.submitter

      if (submitter && submitter.value === 'preview') {
        return
      }

      submitting = true
      dirty = false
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

  async function autosave() {
    if (!autosaveUrl || !csrfToken || saving || !dirty) {
      return
    }

    if (isNew && !hasNewContent()) {
      return
    }

    saving = true
    dirty = false

    const submittedSlug = slugInput ? slugInput.value : ''
    const body = new URLSearchParams({
      'musing[title]': titleInput ? titleInput.value : '',
      'musing[body]': editor.getValue(),
      'musing[slug]': submittedSlug,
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
        clearSlugError()

        if (slugInput && data.slug) {
          if (slugInput.value === submittedSlug) {
            slugInput.value = data.slug
          }

          slugInput.defaultValue = data.slug
          updatePublishedSlugWarning()
        }

        if (isNew && data.id && form) {
          autosaveUrl = `/musings/${data.id}/autosave`
          textarea.dataset.autosaveUrl = autosaveUrl
          isNew = false
          form.setAttribute('action', `/musings/${data.id}`)

          const methodInput = form.querySelector('input[name="_method"]')
          if (methodInput) {
            methodInput.value = 'PUT'
          }

          if (window.history && window.history.replaceState) {
            window.history.replaceState({}, '', `/musings/${data.id}/edit`)
          }
        }

        if (publishStatus) {
          publishStatus.textContent = 'Last edited just now'
        }
      } else {
        const data = await response.json().catch(() => ({}))
        const slugMessages = data.errors && data.errors.slug

        if (slugMessages && slugMessages.length > 0) {
          showSlugError(slugMessages)
        }

        dirty = true
      }
    } catch {
      dirty = true
    } finally {
      saving = false
    }
  }

  if (autosaveUrl) {
    window.setInterval(() => autosave(), AUTOSAVE_INTERVAL_MS)
  }

  window.addEventListener('beforeunload', (event) => {
    if (dirty && !submitting) {
      event.preventDefault()
      event.returnValue = ''
    }
  })

  updateWordCount()
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', initEditor)
} else {
  initEditor()
}
