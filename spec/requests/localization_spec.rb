# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Localization of the HTML UI', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123', locale: nil) }

  def html_lang
    response.body[/<html lang="([^"]+)"/, 1]
  end

  def sign_in_via_form
    post user_session_path, params: { user: { email: user.email, password: 'secret123' } }
  end

  describe 'locale resolution' do
    it 'defaults to French' do
      get new_user_session_path

      expect(html_lang).to eq('fr')
      expect(response.body).to include('Content de te revoir')
    end

    it 'follows the Accept-Language header' do
      get new_user_session_path, headers: { 'Accept-Language' => 'en-GB,en;q=0.9,fr;q=0.8' }

      expect(html_lang).to eq('en')
      expect(response.body).to include('Good to see you again')
    end

    it 'prefers the locale cookie over the Accept-Language header' do
      cookies[:locale] = 'en'

      get new_user_session_path, headers: { 'Accept-Language' => 'fr-FR' }

      expect(html_lang).to eq('en')
    end

    it 'prefers the locale of the signed in user over the cookie' do
      user.update!(locale: 'en')
      sign_in_via_form
      cookies[:locale] = 'fr'

      get dashboard_path

      expect(html_lang).to eq('en')
      expect(response.body).to include('Hello Camille')
    end

    it 'uses the cookie when the signed in user has no locale' do
      sign_in_via_form
      cookies[:locale] = 'en'

      get dashboard_path

      expect(response.body).to include('Hello Camille')
    end

    it 'ignores a cookie that is not an available locale' do
      cookies[:locale] = 'de'

      get new_user_session_path

      expect(html_lang).to eq('fr')
    end

    it 'gives a new account the locale of the interface' do
      post user_registration_path,
           params: { user: { name: 'Sam', email: 'sam@example.com', password: 'secret123' } },
           headers: { 'Accept-Language' => 'en' }

      expect(User.find_by(email: 'sam@example.com').locale).to eq('en')
    end

    it 'does not leak the locale of a request into the next one' do
      get new_user_session_path, headers: { 'Accept-Language' => 'en' }

      expect(I18n.locale).to eq(I18n.default_locale)
    end
  end

  describe 'PATCH /langue' do
    it 'remembers the language in a persistent cookie and goes back to the page' do
      patch locale_path, params: { locale: 'en' }, headers: { 'Referer' => new_user_session_url }

      expect(response).to redirect_to(new_user_session_url)
      expect(response).to have_http_status(:see_other)
      expect(cookies[:locale]).to eq('en')
      expect(response.headers['Set-Cookie']).to match(/locale=en;.*expires=/i)
    end

    it 'shows the next pages in that language' do
      patch locale_path, params: { locale: 'en' }

      get new_user_session_path, headers: { 'Accept-Language' => 'fr' }

      expect(response.body).to include('Good to see you again')
    end

    it 'saves the language of the signed in user' do
      sign_in_via_form

      patch locale_path, params: { locale: 'en' }

      expect(user.reload.locale).to eq('en')
    end

    it 'goes back to the home page without referer' do
      patch locale_path, params: { locale: 'en' }

      expect(response).to redirect_to(new_ui_root_path)
    end

    it 'ignores a language that is not available' do
      sign_in_via_form

      patch locale_path, params: { locale: 'de' }

      expect(response).to have_http_status(:see_other)
      expect(cookies[:locale]).to be_blank
      expect(user.reload.locale).to be_nil
    end
  end

  describe 'JSON API' do
    it 'keeps the default locale in the Devise controllers of the API' do
      cookies[:locale] = 'fr'

      post '/api/v1/signup', params: { user: { name: 'Sam', email: '', password: 'secret123' } },
                             headers: { 'Accept-Language' => 'fr' }, as: :json

      expect(response.parsed_body['errors']).to include("Email can't be blank")
    end
  end
end
