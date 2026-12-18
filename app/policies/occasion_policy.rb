# frozen_string_literal: true

# Voir une occasion : membre du cercle (ou parent d'un membre).
# Créer / modifier / supprimer : admin du cercle (ou parent d'un admin).
class OccasionPolicy < ApplicationPolicy
  class Scope < Scope
    def resolve
      member_ids = User.where(parent_id: user.id).pluck(:id) + [user.id]
      scope.where(group_id: Membership.where(user_id: member_ids).select(:group_id))
    end
  end

  def show?
    member_or_child_member_of?(record.group)
  end

  def create?
    admin_or_child_admin_of?(record.group)
  end

  def update?
    admin_or_child_admin_of?(record.group)
  end

  # Un anniversaire automatique reviendrait à la prochaine synchronisation.
  def destroy?
    return false if record.auto_generated?

    admin_or_child_admin_of?(record.group)
  end
end
