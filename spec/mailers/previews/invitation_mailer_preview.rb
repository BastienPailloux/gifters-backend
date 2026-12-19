# frozen_string_literal: true

# Preview at http://localhost:3000/rails/mailers/invitation_mailer
class InvitationMailerPreview < ActionMailer::Preview
  def invitation_created
    InvitationMailer.invitation_created(Invitation.last, 'paul@example.com')
  end

  def renewal_requested
    InvitationMailer.renewal_requested(Invitation.last)
  end
end
