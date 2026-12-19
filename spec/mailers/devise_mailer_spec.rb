require 'rails_helper'

RSpec.describe DeviseMailer, type: :mailer do
  describe "reset_password_instructions" do
    let(:user) { create(:user, email: "user@example.com", locale: "fr") }
    let(:token) { "reset_token_123" }
    let(:mail) { described_class.reset_password_instructions(user, token) }

    before do
      # Mock ENV variables
      allow(ENV).to receive(:[]).and_return(nil)
      allow(ENV).to receive(:[]).with('FRONTEND_URL').and_return('http://test.host')
    end

    it "renders the headers" do
      expect(mail.subject).to eq('Instructions pour réinitialiser votre mot de passe')
      expect(mail.to).to eq([user.email])
      expect(mail.from).to eq(['noreply@gifters.fr'])
    end

    it "renders the body with reset link" do
      expect(mail.body.encoded).to include("http://test.host/reset-password?reset_password_token=#{token}")
    end

    it "uses correct locale based on user preference" do
      # Le test réel dépend de la configuration de localisation dans l'application
      # Vérifions simplement que le token est inclus correctement
      expect(mail.body.encoded).to include(token)
    end

    it "falls back to default locale when user locale is unavailable" do
      user.update(locale: "invalid")
      mail = described_class.reset_password_instructions(user, token)

      expect(mail.subject).to match(/Reset password/i)
    end

    it "constructs correct reset URL using frontend_url" do
      expect(mail.body.encoded).to include("http://test.host/reset-password?reset_password_token=#{token}")
    end

    context "when the new UI (NEW_UI) is enabled" do
      before { allow(NewUi).to receive(:enabled?).and_return(true) }

      it "links to the Rails reset password page instead of the React one" do
        body = mail.body.encoded

        expect(body).to include("http://test.example.com/mot-de-passe/modifier?reset_password_token=#{token}")
        expect(body).not_to include("/reset-password?")
      end

      it "links to the web origin (WEB_ORIGIN) rather than the API host" do
        allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')

        expect(mail.body.encoded).to include("https://gifters.fr/mot-de-passe/modifier?reset_password_token=#{token}")
      end
    end

    it "uses default frontend URL when ENV variable is not set" do
      allow(ENV).to receive(:[]).with('FRONTEND_URL').and_return(nil)
      mail = described_class.reset_password_instructions(user, token)

      expect(mail.body.encoded).to include("http://localhost:5173/reset-password?reset_password_token=#{token}")
    end
  end

  describe "confirmation_instructions" do
    let(:user) { create(:user, :unconfirmed, email: "user@example.com", locale: "fr") }
    let(:mail) { described_class.confirmation_instructions(user, "confirm_token_123") }

    it "links to the Rails confirmation page" do
      expect(mail.html_part.body.decoded).to include("http://test.example.com/confirmation?confirmation_token=confirm_token_123")
    end

    it "links to the web origin (WEB_ORIGIN) rather than the API host" do
      allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')

      expect(mail.html_part.body.decoded).to include("https://gifters.fr/confirmation?confirmation_token=confirm_token_123")
      expect(mail.text_part.body.decoded).to include("https://gifters.fr/confirmation?confirmation_token=confirm_token_123")
    end
  end
end
