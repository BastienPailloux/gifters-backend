require "rails_helper"

RSpec.describe InvitationMailer, type: :mailer do
  # Nouveau design « Ruban » (GIF-13)
  describe "invitation_created" do
    let(:group) { create(:group, name: 'Famille Pailloux', description: 'Noël chez Mamie') }
    let(:sender) { create(:user, name: 'Claire', locale: 'fr') }
    let(:recipient_email) { 'recipient@example.com' }
    let(:invitation) { create(:invitation, group: group, created_by: sender, code: 'k7p2-mx') }
    let(:mail) { InvitationMailer.invitation_created(invitation, recipient_email) }
    let(:html) { mail.html_part.body.decoded }
    let(:text) { mail.text_part.body.decoded }

    it "renders the headers, in the language of the sender" do
      expect(mail.subject).to match(/\AClaire t’invite dans «.Famille Pailloux.» sur Gifters\z/)
      expect(mail.to).to eq([recipient_email])
      expect(mail.from).to eq(["noreply@gifters.fr"])
    end

    it "says who invites, to which circle, and until when the link works" do
      travel_to Time.zone.local(2026, 12, 19, 10) do
        expect(html).to include('Claire', 'Famille Pailloux', 'Noël chez Mamie')
        expect(html).to include('26 décembre')
        expect(text).to include('Claire', 'Famille Pailloux', '26 décembre')
      end
    end

    it "links to the short link of the Rails UI when NEW_UI is on" do
      allow(NewUi).to receive(:enabled?).and_return(true)
      allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')

      expect(html).to include('https://gifters.fr/i/k7p2-mx')
      expect(text).to include('https://gifters.fr/i/k7p2-mx')
    end

    it "links to the React UI with the token otherwise" do
      allow(NewUi).to receive(:enabled?).and_return(false)

      expect(html).to include(CGI.escapeHTML(invitation.invitation_url))
      expect(text).to include(invitation.invitation_url)
    end

    it "is written in English for an English speaking sender" do
      sender.update!(locale: 'en')

      expect(mail.subject).to eq('Claire invites you to “Famille Pailloux” on Gifters')
    end
  end

  # Lien expiré : l'invité demande un nouveau lien (GIF-13)
  describe "renewal_requested" do
    let(:group) { create(:group, name: 'Famille Pailloux') }
    let(:claire) { create(:user, name: 'Claire', email: 'claire@example.com', locale: 'fr') }
    let(:invitation) { create(:invitation, group: group, created_by: claire) }
    let(:mail) { InvitationMailer.renewal_requested(invitation) }

    before { group.add_user(claire, 'admin') }

    it "asks the inviter for a new link, with the way to the circle" do
      allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')

      expect(mail.to).to eq(['claire@example.com'])
      expect(mail.subject).to include('Famille Pailloux')
      expect(mail.html_part.body.decoded).to include("https://gifters.fr/cercles/#{group.id}")
      expect(mail.text_part.body.decoded).to include("https://gifters.fr/cercles/#{group.id}")
    end

    it "goes to an admin when the inviter left the circle" do
      group.memberships.find_by(user: claire).destroy
      marc = create(:user, email: 'marc@example.com')
      group.add_user(marc, 'admin')

      expect(mail.to).to eq(['marc@example.com'])
    end
  end

  describe "invitation_accepted" do
    let(:group) { create(:group, name: 'Test Group') }
    let(:admin) { create(:user, name: 'Admin User', email: 'admin@example.com', locale: 'fr') }
    let(:user) { create(:user, name: 'New Member') }
    let(:invitation) { create(:invitation, group: group, created_by: admin) }
    let(:mail) { InvitationMailer.invitation_accepted(invitation, user) }

    before do
      create(:membership, user: admin, group: group, role: 'admin')
    end

    it "renders the headers" do
      expect(mail.subject).to eq("Un utilisateur a rejoint votre groupe sur Gifters")
      expect(mail.to).to eq([admin.email])
      expect(mail.from).to eq(["noreply@gifters.fr"])
    end

    it "renders the body with user name" do
      expect(mail.body.encoded).to match(user.name)
    end

    it "renders the body with group name" do
      expect(mail.body.encoded).to match(group.name)
    end

    context "when admin is a managed account" do
      let(:parent) { create(:user, name: 'Parent User', email: 'parent@example.com', locale: 'fr') }
      let(:managed_admin) { create(:user, name: 'Managed Admin', email: 'managed@example.com', parent: parent, account_type: 'managed') }
      let(:invitation) { create(:invitation, group: group, created_by: managed_admin) }
      let(:mail) { InvitationMailer.invitation_accepted(invitation, user) }

      before do
        create(:membership, user: managed_admin, group: group, role: 'admin')
      end

      it "sends email to parent instead of managed account" do
        expect(mail.to).to eq([parent.email])
        expect(mail.to).not_to include(managed_admin.email)
      end

      it "uses parent's locale" do
        parent.update(locale: 'en')
        mail_with_parent_locale = InvitationMailer.invitation_accepted(invitation, user)
        expect(mail_with_parent_locale.subject).to eq("#{user.name} has joined your group on Gifters")
      end
    end
  end
end
