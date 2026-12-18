import { Controller } from "@hotwired/stimulus"

// Flash message (Ruban::FlashComponent): closed by its button or by swiping
// it up on touch screens. With a duration, the Beurre timer bar runs a CSS
// animation (paused on hover and focus) and the message leaves when it ends.
export default class extends Controller {
  static targets = ["timer"]
  static values = { duration: Number }

  static SWIPE_DISTANCE = 40

  timerTargetConnected(timer) {
    timer.style.animationDuration = `${this.durationValue}ms`
  }

  dismiss() {
    this.element.remove()
  }

  touchStart(event) {
    this.startY = event.touches[0].clientY
  }

  touchEnd(event) {
    if (this.startY === undefined) return

    const distance = this.startY - event.changedTouches[0].clientY
    this.startY = undefined
    if (distance > this.constructor.SWIPE_DISTANCE) this.dismiss()
  }
}
