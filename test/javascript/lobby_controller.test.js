import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import { Application } from "@hotwired/stimulus"
import LobbyController from "controllers/lobby_controller"

describe("LobbyController", () => {
  let application

  beforeEach(() => {
    document.body.innerHTML = `
      <div data-controller="lobby">
        <div data-lobby-target="audioLevel">
          <div class="audio-bar bg-gray-300" style="height: 20%"></div>
          <div class="audio-bar bg-gray-300" style="height: 20%"></div>
          <div class="audio-bar bg-gray-300" style="height: 20%"></div>
        </div>
        <video data-lobby-target="video" class="hidden"></video>
        <div data-lobby-target="placeholder">Camera preview</div>
        <button data-lobby-target="micBtn" data-action="click->lobby#toggleMic">
          <svg class="icon-on"></svg>
          <svg class="icon-off hidden"></svg>
        </button>
        <button data-lobby-target="cameraBtn" data-action="click->lobby#toggleCamera">
          <svg class="icon-on"></svg>
          <svg class="icon-off hidden"></svg>
        </button>
      </div>
    `

    // Mock getUserMedia
    const mockStream = {
      getTracks: () => [{ stop: vi.fn(), enabled: true }],
      getAudioTracks: () => [{ enabled: true }],
      getVideoTracks: () => [{ enabled: true }]
    }

    navigator.mediaDevices = {
      getUserMedia: vi.fn().mockResolvedValue(mockStream)
    }

    // Mock AudioContext
    globalThis.AudioContext = vi.fn().mockImplementation(() => ({
      createMediaStreamSource: vi.fn().mockReturnValue({
        connect: vi.fn()
      }),
      createAnalyser: vi.fn().mockReturnValue({
        fftSize: 0,
        smoothingTimeConstant: 0,
        frequencyBinCount: 32,
        getByteFrequencyData: vi.fn()
      }),
      close: vi.fn()
    }))

    application = Application.start()
    application.register("lobby", LobbyController)
  })

  afterEach(() => {
    application.stop()
    document.body.innerHTML = ""
  })

  function getController() {
    const el = document.querySelector("[data-controller='lobby']")
    return application.getControllerForElementAndIdentifier(el, "lobby")
  }

  it("initializes with micEnabled and cameraEnabled true", async () => {
    await vi.waitFor(() => getController())
    const ctrl = getController()
    expect(ctrl.micEnabled).toBe(true)
    expect(ctrl.cameraEnabled).toBe(true)
  })

  it("calls getUserMedia on connect", async () => {
    await vi.waitFor(() => getController())
    expect(navigator.mediaDevices.getUserMedia).toHaveBeenCalledWith({
      video: true,
      audio: true
    })
  })

  describe("toggleMic", () => {
    it("toggles micEnabled state", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      // Wait for getUserMedia to resolve
      await vi.waitFor(() => ctrl.stream)

      ctrl.toggleMic()
      expect(ctrl.micEnabled).toBe(false)

      ctrl.toggleMic()
      expect(ctrl.micEnabled).toBe(true)
    })

    it("does nothing without stream", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      ctrl.stream = null
      expect(() => ctrl.toggleMic()).not.toThrow()
    })
  })

  describe("toggleCamera", () => {
    it("toggles cameraEnabled state", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      await vi.waitFor(() => ctrl.stream)

      ctrl.toggleCamera()
      expect(ctrl.cameraEnabled).toBe(false)

      ctrl.toggleCamera()
      expect(ctrl.cameraEnabled).toBe(true)
    })

    it("shows placeholder when camera disabled", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      await vi.waitFor(() => ctrl.stream)

      ctrl.toggleCamera()
      const placeholder = document.querySelector("[data-lobby-target='placeholder']")
      expect(placeholder.textContent).toBe("Caméra désactivée")
    })
  })

  describe("disconnect", () => {
    it("stops all media tracks", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      await vi.waitFor(() => ctrl.stream)

      const stopSpy = vi.fn()
      ctrl.stream.getTracks = () => [{ stop: stopSpy }]

      ctrl.disconnect()
      expect(stopSpy).toHaveBeenCalled()
    })

    it("closes AudioContext", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()
      await vi.waitFor(() => ctrl.stream)

      const closeSpy = vi.fn()
      ctrl.audioContext = { close: closeSpy }

      ctrl.disconnect()
      expect(closeSpy).toHaveBeenCalled()
    })

    it("cancels animation frame", async () => {
      await vi.waitFor(() => getController())
      const ctrl = getController()

      const spy = vi.spyOn(globalThis, "cancelAnimationFrame")
      ctrl.animationId = 123

      ctrl.disconnect()
      expect(spy).toHaveBeenCalledWith(123)
      spy.mockRestore()
    })
  })
})
