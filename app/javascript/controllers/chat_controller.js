import { Controller } from "@hotwired/stimulus"
import consumer from "channels/consumer"

export default class extends Controller {
  static values = {
    code: String,
    participantId: Number
  }

  static targets = ["sidebar", "chatPanel", "participantsPanel", "chatTab", "participantsTab",
                     "chatMessages", "chatInput", "chatBtn", "participantsBtn", "unreadBadge"]

  connect() {
    this.unreadCount = 0
    this.chatPanelVisible = false
    this.setupChatChannel()
  }

  setupChatChannel() {
    this.chatChannel = consumer.subscriptions.create(
      { channel: "ChatChannel", room_code: this.codeValue },
      {
        received: (data) => {
          this.displayChatMessage(data)

          if (!this.chatPanelVisible) {
            this.unreadCount++
            this.updateUnreadBadge()
          }
        }
      }
    )
  }

  displayChatMessage(data) {
    if (!this.hasChatMessagesTarget) return

    const messageEl = document.createElement("div")
    messageEl.className = "text-sm"
    messageEl.innerHTML = `
      <div class="flex items-baseline space-x-2">
        <span class="text-gray-400 font-medium">${this.escapeHtml(data.sender)}</span>
        <span class="text-gray-500 text-xs">${data.timestamp}</span>
      </div>
      <p class="text-white mt-0.5">${this.escapeHtml(data.content)}</p>
    `
    this.chatMessagesTarget.appendChild(messageEl)
    this.chatMessagesTarget.scrollTop = this.chatMessagesTarget.scrollHeight
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }

  handleChatKeydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      this.sendChatMessage()
    }
  }

  sendChatMessage() {
    if (!this.hasChatInputTarget || !this.chatChannel) return

    const content = this.chatInputTarget.value.trim()
    if (!content) return

    this.chatChannel.perform("send_message", {
      participant_id: this.participantIdValue,
      content: content
    })

    this.chatInputTarget.value = ""
  }

  toggleChat() {
    if (this.hasSidebarTarget) {
      const isHidden = this.sidebarTarget.classList.contains("hidden")

      if (isHidden) {
        this.sidebarTarget.classList.remove("hidden")
        this.showChatPanel()
      } else if (this.chatPanelVisible) {
        this.sidebarTarget.classList.add("hidden")
        this.chatPanelVisible = false
      } else {
        this.showChatPanel()
      }

      this.updateSidebarButtons()
    }
  }

  toggleParticipants() {
    if (this.hasSidebarTarget) {
      const isHidden = this.sidebarTarget.classList.contains("hidden")

      if (isHidden) {
        this.sidebarTarget.classList.remove("hidden")
        this.showParticipantsPanel()
      } else if (!this.chatPanelVisible) {
        this.sidebarTarget.classList.add("hidden")
      } else {
        this.showParticipantsPanel()
      }

      this.updateSidebarButtons()
    }
  }

  showChatPanel() {
    if (this.hasChatPanelTarget && this.hasParticipantsPanelTarget) {
      this.chatPanelTarget.classList.remove("hidden")
      this.participantsPanelTarget.classList.add("hidden")
      this.chatPanelVisible = true

      if (this.hasChatTabTarget && this.hasParticipantsTabTarget) {
        this.chatTabTarget.classList.add("bg-gray-700", "text-white")
        this.chatTabTarget.classList.remove("text-gray-400")
        this.participantsTabTarget.classList.remove("bg-gray-700", "text-white")
        this.participantsTabTarget.classList.add("text-gray-400")
      }

      this.unreadCount = 0
      this.updateUnreadBadge()

      if (this.hasChatMessagesTarget) {
        this.chatMessagesTarget.scrollTop = this.chatMessagesTarget.scrollHeight
      }
    }
  }

  showParticipantsPanel() {
    if (this.hasChatPanelTarget && this.hasParticipantsPanelTarget) {
      this.chatPanelTarget.classList.add("hidden")
      this.participantsPanelTarget.classList.remove("hidden")
      this.chatPanelVisible = false

      if (this.hasChatTabTarget && this.hasParticipantsTabTarget) {
        this.participantsTabTarget.classList.add("bg-gray-700", "text-white")
        this.participantsTabTarget.classList.remove("text-gray-400")
        this.chatTabTarget.classList.remove("bg-gray-700", "text-white")
        this.chatTabTarget.classList.add("text-gray-400")
      }
    }
  }

  updateSidebarButtons() {
    const isVisible = !this.sidebarTarget.classList.contains("hidden")

    if (this.hasChatBtnTarget) {
      this.chatBtnTarget.classList.toggle("bg-gray-600", isVisible && this.chatPanelVisible)
      this.chatBtnTarget.classList.toggle("bg-gray-800", !isVisible || !this.chatPanelVisible)
    }

    if (this.hasParticipantsBtnTarget) {
      this.participantsBtnTarget.classList.toggle("bg-gray-600", isVisible && !this.chatPanelVisible)
      this.participantsBtnTarget.classList.toggle("bg-gray-800", !isVisible || this.chatPanelVisible)
    }
  }

  updateUnreadBadge() {
    if (!this.hasUnreadBadgeTarget) return

    if (this.unreadCount > 0) {
      this.unreadBadgeTarget.textContent = this.unreadCount > 99 ? "99+" : this.unreadCount
      this.unreadBadgeTarget.classList.remove("hidden")
    } else {
      this.unreadBadgeTarget.classList.add("hidden")
    }
  }

  disconnect() {
    this.chatChannel?.unsubscribe()
  }
}
