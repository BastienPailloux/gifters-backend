# frozen_string_literal: true

require 'rails_helper'

# Réserver / annuler un souhait depuis une liste partagée, sans compte (GIF-14), derrière NEW_UI.
RSpec.describe 'Guest reservations', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:owner) { create(:user, name: 'Mamie') }
  let(:stranger) { create(:user) }
  let!(:link) { create(:list_share_link, owner: owner) }
  let!(:wish) { create(:gift_idea, title: 'Foulard bleu', created_by: owner, recipients: [owner]) }

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: 'password' } }
  end

  def reserve(gift: wish, name: 'Paul', email: nil, token: link.token)
    post public_list_reservations_path(token), params: { gift_idea_id: gift.id, name: name, email: email }
  end

  def t_fr(key) = I18n.t(key, locale: :fr)

  describe 'POST /l/:token/reservations' do
    it 'reserves for a new guest without e-mail and remembers it in a cookie' do
      expect { reserve }.to change { User.where(account_type: 'guest').count }.by(1)

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:notice]).to eq(t_fr('list_shares.reserved'))
      wish.reload
      expect(wish.status).to eq('reserved')
      expect(wish.buyer).to be_guest
      expect(wish.buyer.name).to eq('Paul')
      expect(wish.buyer.contact_email).to be_nil
      expect(response.headers['Set-Cookie'].join).to include('guest_user_id=')
    end

    it 'stores the contact e-mail when given' do
      reserve(email: 'Paul@Example.com')

      expect(wish.reload.buyer.contact_email).to eq('paul@example.com')
    end

    it 'succeeds with the e-mail of an existing account without revealing or touching it' do
      account = create(:user, name: 'Compte', email: 'compte@example.com')

      reserve(email: 'compte@example.com')

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:notice]).to eq(t_fr('list_shares.reserved'))
      expect(flash[:alert]).to be_nil
      expect(wish.reload.status).to eq('reserved')
      expect(wish.buyer).not_to eq(account)
      expect(account.reload.name).to eq('Compte')
    end

    it 'refuses a blank name and creates nothing' do
      expect { reserve(name: ' ') }.not_to change(User, :count)

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:alert]).to eq(t_fr('list_shares.name_required'))
      expect(wish.reload.status).to eq('available')
    end

    it 'refuses an invalid e-mail from a new visitor: no guest, nothing reserved' do
      expect { reserve(email: 'paul@') }.not_to change(User, :count)

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:alert]).to eq(t_fr('list_shares.email_invalid'))
      expect(wish.reload.status).to eq('available')
    end

    it 'refuses an invalid e-mail from an existing guest: nothing reserved, guest unchanged' do
      reserve
      guest = wish.reload.buyer
      other = create(:gift_idea, created_by: owner, recipients: [owner])

      reserve(gift: other, name: 'Pierre', email: 'paul@')

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:alert]).to eq(t_fr('list_shares.email_invalid'))
      expect(other.reload.status).to eq('available')
      expect(guest.reload.name).to eq('Paul')
    end

    it 'reuses the same guest for a second reservation' do
      other = create(:gift_idea, created_by: owner, recipients: [owner])
      reserve
      expect { reserve(gift: other) }.not_to change(User, :count)

      expect(other.reload.buyer).to eq(wish.reload.buyer)
    end

    it 'answers already reserved (no 500) for a wish taken meanwhile' do
      wish.reserve!(stranger)

      reserve

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq(t_fr('list_shares.already_reserved'))
      expect(wish.reload.buyer).to eq(stranger)
    end

    it 'answers reserved (not already reserved) when the guest re-reserves their own wish' do
      reserve
      reserve

      expect(flash[:notice]).to eq(t_fr('list_shares.reserved'))
      expect(flash[:alert]).to be_nil
    end

    it 'answers reserved when a signed-in member re-reserves their own wish' do
      sign_in_as(stranger)
      reserve
      reserve

      expect(flash[:notice]).to eq(t_fr('list_shares.reserved'))
      expect(flash[:alert]).to be_nil
    end

    it 'answers already reserved when the wish is taken between the lookup and the write' do
      allow_any_instance_of(GiftIdea).to receive(:reserve!).and_raise(GiftIdea::Reservation::InvalidTransition)

      reserve

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq(t_fr('list_shares.already_reserved'))
    end

    it 'answers 404 for a secret idea' do
      secret = create(:gift_idea, created_by: stranger, recipients: [owner])

      reserve(gift: secret)

      expect(response).to have_http_status(:not_found)
      expect(secret.reload.status).to eq('available')
    end

    it 'answers 404 for a wish of another recipient' do
      other = create(:gift_idea, created_by: stranger, recipients: [stranger])

      reserve(gift: other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload.status).to eq('available')
    end

    it 'answers 404 for a revoked token' do
      link.revoke!

      expect { reserve }.not_to change(User, :count)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.status).to eq('available')
    end

    it 'lets a signed-in member reserve in their own name, without creating a guest' do
      sign_in_as(stranger)

      expect { reserve }.not_to change(User, :count)

      expect(wish.reload.buyer).to eq(stranger)
    end

    it 'sends the signed-in owner to the dashboard without reserving' do
      sign_in_as(owner)

      reserve

      expect(response).to redirect_to(dashboard_path)
      expect(wish.reload.status).to eq('available')
    end

    it 'sends the parent of a managed owner to the dashboard without reserving' do
      parent = create(:user)
      child = create(:managed_user, parent: parent)
      child_link = create(:list_share_link, owner: child)
      child_wish = create(:gift_idea, created_by: parent, recipients: [child])
      sign_in_as(parent)

      reserve(gift: child_wish, token: child_link.token)

      expect(response).to redirect_to(dashboard_path)
      expect(child_wish.reload.status).to eq('available')
    end

    it 'shows the owner an available wish whatever the guest did' do
      reserve

      expect(wish.reload.display_status_for(owner)).to eq(:available)
    end

    it 'shows the guest a "reserved by you" mark and a cancel button' do
      reserve

      get public_list_path(link.token)

      expect(response.body).to include(t_fr('list_shares.reserved_by_you'), t_fr('list_shares.cancel'))
      expect(response.body).to include(public_list_reservation_path(link.token, wish))
    end

    it 'shows the reservation form on available wishes' do
      get public_list_path(link.token)

      expect(response.body).to include(public_list_reservations_path(link.token), t_fr('list_shares.reserve'))
    end

    context 'when the rate limit is reached' do
      before { allow(GuestReservationsController.cache_store).to receive(:increment).and_return(1000) }

      it 'answers 429' do
        reserve

        expect(response).to have_http_status(:too_many_requests)
        expect(wish.reload.status).to eq('available')
      end
    end
  end

  describe 'DELETE /l/:token/reservations/:gift_idea_id' do
    it 'lets the guest of the cookie cancel' do
      reserve

      delete public_list_reservation_path(link.token, wish)

      expect(response).to redirect_to(public_list_path(link.token))
      expect(flash[:notice]).to eq(t_fr('list_shares.cancelled'))
      expect(wish.reload.status).to eq('available')
      expect(wish.buyer).to be_nil
    end

    it 'answers 404 to another guest and keeps the reservation' do
      reserve
      buyer = wish.reload.buyer
      cookies.delete('guest_user_id')

      delete public_list_reservation_path(link.token, wish)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.buyer).to eq(buyer)
    end

    it 'answers 404 without cookie' do
      wish.reserve!(create(:guest_user))

      delete public_list_reservation_path(link.token, wish)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.status).to eq('reserved')
    end

    it 'lets a signed-in member cancel their own reservation, ignoring a guest cookie' do
      sign_in_as(stranger)
      reserve

      delete public_list_reservation_path(link.token, wish)

      expect(response).to redirect_to(public_list_path(link.token))
      expect(wish.reload.status).to eq('available')
    end

    it 'sends the signed-in owner to the dashboard' do
      sign_in_as(owner)

      delete public_list_reservation_path(link.token, wish)

      expect(response).to redirect_to(dashboard_path)
    end

    it 'answers 404 for a revoked token' do
      reserve
      link.revoke!

      delete public_list_reservation_path(link.token, wish)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.status).to eq('reserved')
    end
  end

  describe 'a first name too long' do
    it 'says the first name is too long, not missing, and reserves nothing' do
      expect { reserve(name: 'a' * 51) }.not_to(change(User, :count))

      expect(flash[:alert]).to eq(t_fr('list_shares.name_too_long'))
      expect(wish.reload.status).to eq('available')
    end

    it 'caps the first name field at 50 characters' do
      get public_list_path(link.token)

      expect(response.body).to include('maxlength="50"')
    end
  end

  describe 'signing out on a shared computer' do
    it 'forgets the guest of the browser: the next visitor cannot cancel its reservations' do
      reserve
      sign_in_as(stranger)
      delete destroy_user_session_path

      delete public_list_reservation_path(link.token, wish)

      expect(response).to have_http_status(:not_found)
      expect(wish.reload.status).to eq('reserved')
    end
  end
end
