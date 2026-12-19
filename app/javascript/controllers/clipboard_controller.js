import { Controller } from "@hotwired/stimulus"

// Copy button (Ruban::InvitationLinkComponent): copies the text value, then shows
// "Copié" on the button for two seconds. The native share sheet of the Hotwire
// Native apps comes with GIF-26.
export default class extends Controller {
  static targets = ["button"]
  static values = { text: String }

  static FEEDBACK_DURATION = 2000

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
    } catch {
      return // no clipboard (insecure origin, permission refused): the link stays readable
    }
    if (!this.hasButtonTarget) return

    const button = this.buttonTarget
    this.label ??= button.textContent
    button.textContent = button.dataset.copiedLabel
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => { button.textContent = this.label }, this.constructor.FEEDBACK_DURATION)
  }

  disconnect() {
    clearTimeout(this.timeout)
  }
}
