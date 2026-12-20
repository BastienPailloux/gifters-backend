# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CurrentGuest, type: :controller do
  controller(ApplicationController) do
    include CurrentGuest

    def show
      render plain: current_guest&.id.to_s
    end

    def create
      guest = find_or_create_guest!(name: params[:name], contact_email: params[:contact_email])
      render plain: guest.id.to_s
    end
  end

  include Devise::Test::ControllerHelpers

  before do
    routes.draw do
      get 'show' => 'anonymous#show'
      post 'create' => 'anonymous#create'
    end
  end

  describe '#current_guest' do
    it 'is nil without a cookie' do
      get :show
      expect(response.body).to eq('')
    end

    it 'returns the guest named by the signed cookie' do
      guest = create(:guest_user)
      cookies.signed[:guest_user_id] = guest.id
      get :show
      expect(response.body).to eq(guest.id.to_s)
    end

    it 'ignores a signed cookie pointing at a standard account' do
      user = create(:user)
      cookies.signed[:guest_user_id] = user.id
      get :show
      expect(response.body).to eq('')
    end

    it 'ignores an unsigned raw cookie value' do
      guest = create(:guest_user)
      cookies[:guest_user_id] = guest.id
      get :show
      expect(response.body).to eq('')
    end
  end

  describe '#find_or_create_guest!' do
    it 'creates a guest and sets a signed permanent cookie' do
      expect { post :create, params: { name: 'Mamie', contact_email: ' Mamie@Example.COM ' } }
        .to change(User, :count).by(1)
      guest = User.find(response.body)
      expect(guest).to be_guest
      expect(guest.name).to eq('Mamie')
      expect(guest.contact_email).to eq('mamie@example.com')
      expect(cookies.signed[:guest_user_id]).to eq(guest.id)
      set_cookie = response.headers['Set-Cookie']
      expect(set_cookie).to match(/httponly/i)
      expect(set_cookie).to match(/samesite=lax/i)
      expect(set_cookie).to match(/expires=/i)
    end

    it 'stores a blank contact_email as nil' do
      post :create, params: { name: 'Mamie', contact_email: '  ' }
      expect(User.find(response.body).contact_email).to be_nil
    end

    it 'reuses the current guest and updates name and email when given' do
      guest = create(:guest_user, name: 'Old')
      cookies.signed[:guest_user_id] = guest.id
      expect { post :create, params: { name: 'New', contact_email: 'new@example.com' } }
        .not_to change(User, :count)
      expect(response.body).to eq(guest.id.to_s)
      expect(guest.reload.name).to eq('New')
      expect(guest.contact_email).to eq('new@example.com')
    end

    it 'raises RecordInvalid on a blank name' do
      expect { post :create, params: { name: '', contact_email: nil } }
        .to raise_error(ActiveRecord::RecordInvalid)
    end

    it 'creates a new guest when the cookie points at a standard account' do
      user = create(:user)
      cookies.signed[:guest_user_id] = user.id
      expect { post :create, params: { name: 'Mamie' } }.to change(User, :count).by(1)
      expect(response.body).not_to eq(user.id.to_s)
    end
  end
end
