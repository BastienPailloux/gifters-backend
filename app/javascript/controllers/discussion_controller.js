import { Controller } from "@hotwired/stimulus"

// Gift discussion (Ruban::DiscussionComponent). Messages are broadcast with the same HTML
// to everyone, so each one carries a hidden delete button: shown here only on the viewer's
// own messages, including the ones appended live. The server checks the author anyway.
export default class extends Controller {
  static targets = ["delete"]
  static values = { viewerId: String }

  deleteTargetConnected(button) {
    button.hidden = button.dataset.authorId !== this.viewerIdValue
  }
}
