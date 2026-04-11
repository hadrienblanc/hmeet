import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import { Application } from "@hotwired/stimulus"
import ChatController from "controllers/chat_controller"

// Mock ActionCable consumer
vi.mock("channels/consumer", () => ({
  default: {
    subscriptions: {
      create: () => ({ perform: vi.fn(), unsubscribe: vi.fn() })
    }
  }
}))

describe("ChatController", () => {
  let application

  beforeEach(() => {
    document.body.innerHTML = `
      <div data-controller="chat"
           data-chat-code-value="testroom"
           data-chat-participant-id-value="1">
        <div data-chat-target="sidebar" class="hidden">
          <button data-chat-target="chatTab">Chat</button>
          <button data-chat-target="participantsTab">Participants</button>
          <div data-chat-target="chatPanel">
            <div data-chat-target="chatMessages"></div>
            <input data-chat-target="chatInput" data-action="keydown->chat#handleChatKeydown">
          </div>
          <div data-chat-target="participantsPanel" class="hidden"></div>
        </div>
        <button data-chat-target="chatBtn" data-action="click->chat#toggleChat" class="bg-gray-800"></button>
        <button data-chat-target="participantsBtn" data-action="click->chat#toggleParticipants" class="bg-gray-800"></button>
        <span data-chat-target="unreadBadge" class="hidden"></span>
      </div>
    `
    application = Application.start()
    application.register("chat", ChatController)
  })

  afterEach(() => {
    application.stop()
    document.body.innerHTML = ""
  })

  function getController() {
    const el = document.querySelector("[data-controller='chat']")
    return application.getControllerForElementAndIdentifier(el, "chat")
  }

  describe("updateUnreadBadge", () => {
    it("shows badge with count", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 5
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-chat-target='unreadBadge']")
      expect(badge.classList.contains("hidden")).toBe(false)
      expect(badge.textContent).toBe("5")
    })

    it("hides badge when count is 0", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 0
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-chat-target='unreadBadge']")
      expect(badge.classList.contains("hidden")).toBe(true)
    })

    it("caps at 99+", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.unreadCount = 150
      ctrl.updateUnreadBadge()

      const badge = document.querySelector("[data-chat-target='unreadBadge']")
      expect(badge.textContent).toBe("99+")
    })
  })

  describe("escapeHtml", () => {
    it("escapes HTML tags", async () => {
      await vi.waitFor(() => getController())
      expect(getController().escapeHtml("<b>bold</b>")).toBe("&lt;b&gt;bold&lt;/b&gt;")
    })
  })

  describe("toggleChat", () => {
    it("shows sidebar on first toggle", async () => {
      await vi.waitFor(() => getController())
      getController().toggleChat()

      const sidebar = document.querySelector("[data-chat-target='sidebar']")
      expect(sidebar.classList.contains("hidden")).toBe(false)
    })

    it("hides sidebar on second toggle", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.toggleChat()
      ctrl.toggleChat()

      const sidebar = document.querySelector("[data-chat-target='sidebar']")
      expect(sidebar.classList.contains("hidden")).toBe(true)
    })
  })

  describe("displayChatMessage", () => {
    it("adds message to chat messages", async () => {
      await vi.waitFor(() => getController())
      getController().displayChatMessage({
        sender: "User1",
        content: "Hello!",
        timestamp: "14:30"
      })

      const messages = document.querySelector("[data-chat-target='chatMessages']")
      expect(messages.children.length).toBe(1)
      expect(messages.textContent).toContain("User1")
      expect(messages.textContent).toContain("Hello!")
    })

    it("escapes sender and content", async () => {
      await vi.waitFor(() => getController())
      getController().displayChatMessage({
        sender: "<script>",
        content: "<img onerror=alert(1)>",
        timestamp: "14:30"
      })

      const messages = document.querySelector("[data-chat-target='chatMessages']")
      expect(messages.innerHTML).not.toContain("<script>")
      expect(messages.innerHTML).not.toContain("<img")
    })
  })

  describe("disconnect", () => {
    it("unsubscribes from chat channel", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      const unsub = vi.fn()
      ctrl.chatChannel = { unsubscribe: unsub }

      ctrl.disconnect()
      expect(unsub).toHaveBeenCalled()
    })
  })
})
