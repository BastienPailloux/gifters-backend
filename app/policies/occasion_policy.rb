# frozen_string_literal: true

# Voir une occasion : membre du cercle (ou parent d'un membre).
# Créer / modifier / supprimer : admin du cercle (ou parent d'un admin).
# Tirage au sort : le voir = membre, le régler et le lancer = admin.
class OccasionPolicy < ApplicationPolicy
  class Scope < Scope
    def resolve
      scope.for_user(user)
    end
  end

  def show?
    member_or_child_member_of?(record.group)
  end

  # À autoriser sur `group.occasions.build(...)` : sans cercle, refus.
  def create?
    admin_of_group?
  end

  def update?
    admin_of_group?
  end

  # Un anniversaire automatique reviendrait à la prochaine synchronisation.
  def destroy?
    return false if record.auto_generated?

    admin_of_group?
  end

  # Tirage au sort (GIF-12) : l'état du tirage et sa propre cible (Occasion#secret_santa_assignments_for).
  def show_secret_santa?
    show?
  end

  # Activer, choisir participants / budget / exclusions. Les règles du tirage lui-même (activé,
  # occasion pas passée, tirage possible) sont dans Occasion::Draw, avec un message clair.
  def configure_secret_santa?
    admin_of_group?
  end

  def draw?
    admin_of_group?
  end

  private

  def admin_of_group?
    group = record.is_a?(Occasion) ? record.group : nil
    group.present? && admin_or_child_admin_of?(group)
  end
end
