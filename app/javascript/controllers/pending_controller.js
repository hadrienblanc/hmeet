import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    acceptUrl: String,
    rejectUrl: String
  }

  accept(event) {
    const row = event.currentTarget.closest("[data-participant-id]")
    const participantId = row.dataset.participantId

    this.performAction(this.acceptUrlValue, participantId, row)
  }

  reject(event) {
    const row = event.currentTarget.closest("[data-participant-id]")
    const participantId = row.dataset.participantId

    this.performAction(this.rejectUrlValue, participantId, row)
  }

  performAction(url, participantId, row) {
    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content

    fetch(url, {
      method: "POST",
      headers: {
        "X-CSRF-Token": csrfToken,
        "Content-Type": "application/x-www-form-urlencoded"
      },
      body: `participant_id=${participantId}`
    }).then(response => {
      if (response.ok && row) {
        row.remove()
        this.updateEmptyState()
      }
    })
  }

  updateEmptyState() {
    const rows = this.element.querySelectorAll("[data-participant-id]")
    const badge = document.getElementById("pending-badge")

    if (badge) {
      if (rows.length === 0) {
        badge.classList.add("hidden")
      } else {
        badge.textContent = rows.length
      }
    }

    if (rows.length === 0) {
      this.element.innerHTML = '<p class="text-gray-400 text-sm text-center py-2">Aucune demande en attente</p>'
    }
  }
}
