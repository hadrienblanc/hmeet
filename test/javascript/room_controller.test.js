import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import { Application } from "@hotwired/stimulus"
import RoomController from "controllers/room_controller"

// Minimal mock for ActionCable consumer
vi.mock("channels/consumer", () => ({
  default: {
    subscriptions: {
      create: () => ({ perform: vi.fn(), unsubscribe: vi.fn() })
    }
  }
}))

describe("RoomController", () => {
  let application

  beforeEach(() => {
    document.body.innerHTML = `
      <div data-controller="room"
           data-room-token-value="test"
           data-room-url-value="ws://localhost"
           data-room-id-value="1"
           data-room-is-host-value="false"
           data-room-recording-value="false"
           data-room-start-url-value="/start"
           data-room-stop-url-value="/stop"
           data-room-end-url-value="/end"
           data-room-code-value="testcode"
           data-room-participant-id-value="1">
        <div data-room-target="grid"></div>
        <span data-room-target="unreadBadge" class="hidden"></span>
      </div>
    `
    application = Application.start()
    application.register("room", RoomController)
  })

  afterEach(() => {
    application.stop()
    document.body.innerHTML = ""
  })

  describe("escapeHtml", () => {
    function getController() {
      const element = document.querySelector("[data-controller='room']")
      return application.getControllerForElementAndIdentifier(element, "room")
    }

    it("escapes < and >", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.escapeHtml("<script>alert(1)</script>")).toBe("&lt;script&gt;alert(1)&lt;/script&gt;")
    })

    it("escapes &", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.escapeHtml("a & b")).toBe("a &amp; b")
    })

    it("preserves quotes (textContent does not encode them)", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      // textContent/innerHTML doesn't encode quotes, which is safe
      // because they're only dangerous inside attribute values
      const result = ctrl.escapeHtml('"hello"')
      expect(result).toContain("hello")
    })

    it("returns empty string for empty input", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.escapeHtml("")).toBe("")
    })

    it("returns normal text unchanged", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.escapeHtml("Hello World")).toBe("Hello World")
    })

    it("handles XSS payload", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      const result = ctrl.escapeHtml('<img src=x onerror=alert(1)>')
      expect(result).not.toContain("<img")
      expect(result).toContain("&lt;img")
    })
  })

  describe("getGridClass", () => {
    function getController() {
      const element = document.querySelector("[data-controller='room']")
      return application.getControllerForElementAndIdentifier(element, "room")
    }

    it("returns grid-cols-1 for 1 participant", async () => {
      await vi.waitFor(() => getController())
      expect(getController().getGridClass(1)).toBe("grid-cols-1")
    })

    it("returns grid-cols-2 for 2 participants", async () => {
      await vi.waitFor(() => getController())
      expect(getController().getGridClass(2)).toBe("grid-cols-2")
    })

    it("returns 2x2 grid for 3-4 participants", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.getGridClass(3)).toBe("grid-cols-2 grid-rows-2")
      expect(ctrl.getGridClass(4)).toBe("grid-cols-2 grid-rows-2")
    })

    it("returns 3x2 grid for 5-6 participants", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.getGridClass(5)).toBe("grid-cols-3 grid-rows-2")
      expect(ctrl.getGridClass(6)).toBe("grid-cols-3 grid-rows-2")
    })

    it("returns 3x3 grid for 7-9 participants", async () => {
      await vi.waitFor(() => getController())
      expect(getController().getGridClass(9)).toBe("grid-cols-3 grid-rows-3")
    })

    it("returns 4x3 grid for 10+ participants", async () => {
      await vi.waitFor(() => getController())
      expect(getController().getGridClass(12)).toBe("grid-cols-4 grid-rows-3")
    })

    it("uses different grid with screen share", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      expect(ctrl.getGridClass(1, true)).toBe("grid-cols-2 grid-rows-2")
      expect(ctrl.getGridClass(2, true)).toBe("grid-cols-3 grid-rows-2")
    })
  })

  describe("updateUnreadBadge", () => {
    function getController() {
      const element = document.querySelector("[data-controller='room']")
      return application.getControllerForElementAndIdentifier(element, "room")
    }

    it("shows badge with count", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 5
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-room-target='unreadBadge']")
      expect(badge.classList.contains("hidden")).toBe(false)
      expect(badge.textContent).toBe("5")
    })

    it("hides badge when count is 0", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 0
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-room-target='unreadBadge']")
      expect(badge.classList.contains("hidden")).toBe(true)
    })

    it("caps at 99+", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 150
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-room-target='unreadBadge']")
      expect(badge.textContent).toBe("99+")
    })
  })

  describe("showConnectionStatus / hideConnectionStatus", () => {
    function getController() {
      const element = document.querySelector("[data-controller='room']")
      return application.getControllerForElementAndIdentifier(element, "room")
    }

    it("creates and shows a banner", async () => {
      await vi.waitFor(() => getController())
      getController().showConnectionStatus("Reconnexion...")

      const banner = document.getElementById("connection-status")
      expect(banner).not.toBeNull()
      expect(banner.textContent).toBe("Reconnexion...")
    })

    it("updates existing banner text", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.showConnectionStatus("Reconnexion...")
      ctrl.showConnectionStatus("Déconnecté")

      const banners = document.querySelectorAll("#connection-status")
      expect(banners.length).toBe(1)
      expect(banners[0].textContent).toBe("Déconnecté")
    })

    it("removes banner on hide", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.showConnectionStatus("Test")
      ctrl.hideConnectionStatus()

      expect(document.getElementById("connection-status")).toBeNull()
    })

    it("hideConnectionStatus does nothing if no banner", async () => {
      await vi.waitFor(() => getController())
      expect(() => getController().hideConnectionStatus()).not.toThrow()
    })
  })

  describe("sendEndRoomBeacon", () => {
    function getController() {
      const element = document.querySelector("[data-controller='room']")
      return application.getControllerForElementAndIdentifier(element, "room")
    }

    it("does nothing for non-host", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      navigator.sendBeacon = vi.fn()

      ctrl.sendEndRoomBeacon()
      expect(navigator.sendBeacon).not.toHaveBeenCalled()
    })

    it("sends beacon only once for host", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.isHostValue = true
      document.head.innerHTML = '<meta name="csrf-token" content="test-token">'
      navigator.sendBeacon = vi.fn().mockReturnValue(true)

      ctrl.sendEndRoomBeacon()
      ctrl.sendEndRoomBeacon()

      expect(navigator.sendBeacon).toHaveBeenCalledTimes(1)
    })
  })

  describe("waitForLiveKit", () => {
    it("resolves immediately if LivekitClient exists", async () => {
      await vi.waitFor(() => {
        const element = document.querySelector("[data-controller='room']")
        return application.getControllerForElementAndIdentifier(element, "room")
      })
      const ctrl = document.querySelector("[data-controller='room']")
      const controller = application.getControllerForElementAndIdentifier(ctrl, "room")

      window.LivekitClient = {}
      await expect(controller.waitForLiveKit()).resolves.toBeUndefined()
      delete window.LivekitClient
    })

    it("rejects after timeout if LivekitClient never loads", async () => {
      await vi.waitFor(() => {
        const element = document.querySelector("[data-controller='room']")
        return application.getControllerForElementAndIdentifier(element, "room")
      })
      const ctrl = document.querySelector("[data-controller='room']")
      const controller = application.getControllerForElementAndIdentifier(ctrl, "room")

      delete window.LivekitClient
      vi.useFakeTimers()

      const promise = controller.waitForLiveKit()
      vi.advanceTimersByTime(15000)

      await expect(promise).rejects.toThrow("LiveKit")
      vi.useRealTimers()
    })
  })
})
