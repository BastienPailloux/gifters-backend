# frozen_string_literal: true

module Serializers
  class UserSerializer
    def self.serialize_compact(user)
      { id: user.id, name: user.name, account_type: user.account_type }
    end

    def self.serialize_full(user, current_user)
      common_groups = user.groups & current_user.groups
      common_group_ids = common_groups.map(&:id).to_set

      children = User.where(parent_id: current_user.id).to_a
      children_ids = children.map(&:id)
      via_children_groups = if children_ids.any?
        Group.joins(:memberships)
             .where(memberships: { user_id: user.id })
             .where(id: Group.joins(:memberships).where(memberships: { user_id: children_ids }).select(:id))
             .where.not(id: common_group_ids)
             .distinct
             .to_a
      else
        []
      end

      visible_child_ids = current_user.common_groups_with_users_ids
      managed_children = User.where(parent_id: user.id)
                             .where(id: visible_child_ids)
                             .map { |c| serialize_compact(c) }
      {
        id:                        user.id,
        name:                      user.name,
        account_type:              user.account_type,
        common_groups:             common_groups.map { |g| { id: g.id, name: g.name } },
        common_groups_via_children: via_children_groups.map { |g|
          child = children.find { |c| Membership.exists?(user_id: c.id, group_id: g.id) }
          { id: g.id, name: g.name, via_child: child ? { id: child.id, name: child.name } : nil }
        },
        managed_children:          managed_children
      }
    end
  end
end
