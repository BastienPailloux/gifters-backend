# frozen_string_literal: true

# Désinscription en un clic d'un type d'e-mail (GIF-16), depuis le lien d'un e-mail de
# NotificationMailer, sans session : le jeton signé (User#unsubscribe_token, lié à l'adresse)
# désigne la personne, `type` l'interrupteur (Notification::PREFERENCES).
#
# GET montre un bouton sans rien changer (les scanners d'e-mails ouvrent les liens) ; POST coupe
# l'interrupteur. POST est aussi la cible du bouton « Se désabonner » des clients mail
# (List-Unsubscribe-Post, RFC 8058), envoyé sans cookie ni jeton CSRF : le jeton du lien suffit.
class UnsubscribesController < ApplicationController
  # La page : on limite les essais par IP, jetons inconnus compris (déclaré avant set_user). Pas le
  # POST : en un clic, il vient des serveurs des fournisseurs de messagerie (beaucoup de personnes,
  # peu d'IP) et un 429 ferait perdre la désinscription ; le jeton signé ne se devine pas.
  rate_limit to: 30, within: 1.minute, only: :show, name: 'unsubscribe_lookups',
             with: -> { head :too_many_requests }
  skip_forgery_protection only: :create
  before_action :no_index, :set_user_and_preference

  layout 'auth'

  def show; end

  def create
    # Un seul booléen : sans les validations du compte, qu'un vieux compte invalide ne bloque pas.
    @user.update_columns(Notification::PREFERENCES.fetch(@preference) => false, updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    render :done
  end

  private

  def no_index
    response.set_header('X-Robots-Tag', 'noindex, nofollow')
  end

  def set_user_and_preference
    @preference = params[:type].to_s
    @user = User.find_by_token_for(:unsubscribe, params[:token].to_s) if Notification::KINDS.include?(@preference)
    render :not_found, status: :not_found unless @user
  end
end
