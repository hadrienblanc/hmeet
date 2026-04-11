import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import { Application } from "@hotwired/stimulus"
import PendingController from "controllers/pending_controller"

describe("PendingController", () => {
  let application

  beforeEach(() => {
    document.head.innerHTML = '<meta name="csrf-token" content="test-csrf">'
    document.body.innerHTML = `
      <div data-controller="pending"
           data-pending-accept-url-value="/rooms/1/accept_participant"
           data-pending-reject-url-value="/rooms/1/reject_participant">
        <div data-participant-id="10" class="participant-row">
          <span>User 1</span>
          <button data-action="click->pending#accept" class="accept-btn">Accept</button>
          <button data-action="click->pending#reject" class="reject-btn">Reject</button>
        </div>
        <div data-participant-id="20" class="participant-row">
          <span>User 2</span>
          <button data-action="click->pending#accept" class="accept-btn">Accept</button>
          <button data-action="click->pending#reject" class="reject-btn">Reject</button>
        </div>
      </div>
    `

    globalThis.fetch = vi.fn().mockResolvedValue({ ok: true })

    application = Application.start()
    application.register("pending", PendingController)
  })

  afterEach(() => {
    application.stop()
    document.body.innerHTML = ""
    document.head.innerHTML = ""
  })

  function getController() {
    const el = document.querySelector("[data-controller='pending']")
    return application.getControllerForElementAndIdentifier(el, "pending")
  }

  describe("accept", () => {
    it("sends POST to accept URL with participant_id", async () => {
      await vi.waitFor(() => getController())

      const btn = document.querySelector("[data-participant-id='10'] .accept-btn")
      btn.click()

      await vi.waitFor(() => fetch.mock.calls.length > 0)

      expect(fetch).toHaveBeenCalledWith(
        "/rooms/1/accept_participant",
        expect.objectContaining({
          method: "POST",
          body: "participant_id=10"
        })
      )
    })

    it("removes participant row on success", async () => {
      await vi.waitFor(() => getController())

      const btn = document.querySelector("[data-participant-id='10'] .accept-btn")
      btn.click()

      await vi.waitFor(() => !document.querySelector("[data-participant-id='10']"))

      expect(document.querySelector("[data-participant-id='10']")).toBeNull()
      expect(document.querySelector("[data-participant-id='20']")).not.toBeNull()
    })
  })

  describe("reject", () => {
    it("sends POST to reject URL with participant_id", async () => {
      await vi.waitFor(() => getController())

      const btn = document.querySelector("[data-participant-id='20'] .reject-btn")
      btn.click()

      await vi.waitFor(() => fetch.mock.calls.length > 0)

      expect(fetch).toHaveBeenCalledWith(
        "/rooms/1/reject_participant",
        expect.objectContaining({
          method: "POST",
          body: "participant_id=20"
        })
      )
    })
  })

  describe("updateEmptyState", () => {
    it("shows empty message when all participants handled", async () => {
      await vi.waitFor(() => getController())

      // Accept both participants
      const btn1 = document.querySelector("[data-participant-id='10'] .accept-btn")
      btn1.click()
      await vi.waitFor(() => !document.querySelector("[data-participant-id='10']"))

      const btn2 = document.querySelector("[data-participant-id='20'] .accept-btn")
      btn2.click()
      await vi.waitFor(() => !document.querySelector("[data-participant-id='20']"))

      const container = document.querySelector("[data-controller='pending']")
      expect(container.textContent).toContain("Aucune demande en attente")
    })

    it("updates pending badge count", async () => {
      await vi.waitFor(() => getController())

      // Add a badge to the DOM
      const badge = document.createElement("span")
      badge.id = "pending-badge"
      badge.textContent = "2"
      document.body.appendChild(badge)

      const btn = document.querySelector("[data-participant-id='10'] .accept-btn")
      btn.click()
      await vi.waitFor(() => !document.querySelector("[data-participant-id='10']"))

      expect(badge.textContent).toBe("1")
    })

    it("hides badge when no participants left", async () => {
      await vi.waitFor(() => getController())

      const badge = document.createElement("span")
      badge.id = "pending-badge"
      badge.textContent = "2"
      document.body.appendChild(badge)

      // Remove both
      const btn1 = document.querySelector("[data-participant-id='10'] .accept-btn")
      btn1.click()
      await vi.waitFor(() => !document.querySelector("[data-participant-id='10']"))

      const btn2 = document.querySelector("[data-participant-id='20'] .accept-btn")
      btn2.click()
      await vi.waitFor(() => !document.querySelector("[data-participant-id='20']"))

      expect(badge.classList.contains("hidden")).toBe(true)
    })
  })
})
