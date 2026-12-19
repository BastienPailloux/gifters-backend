# frozen_string_literal: true

# Welcome page of an invitation (GIF-13).
module InvitationsHelper
  NAMED_MEMBERS = 3

  # "Claire, Marc, Mamie et 6 autres sont déjà dans le cercle."
  def members_sentence(members)
    names = members.map(&:name)
    return t('invitations.members.none') if names.empty?

    shown = names.first(NAMED_MEMBERS)
    others = names.size - shown.size
    shown << t('invitations.members.others', count: others) if others.positive?
    t('invitations.members.sentence', count: names.size, names: shown.to_sentence)
  end
end
