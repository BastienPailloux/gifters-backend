# frozen_string_literal: true

require 'rails_helper'

# Rappels « Occasion dans 30 jours et 7 jours » (GIF-16).
RSpec.describe Occasion::Reminders, type: :model do
  include ActiveJob::TestHelper

  let(:today) { Date.new(2026, 11, 24) }
  let(:circle) { create(:group, name: 'Famille Martin') }
  let(:camille) { create(:user, name: 'Camille') }
  let(:marc) { create(:user, name: 'Marc') }

  before { [camille, marc].each { |user| create(:membership, user: user, group: circle) } }

  def deliver
    described_class.deliver_due!(today: today)
  end

  def reminded
    Notification.where(kind: 'occasion_reminder').map(&:user)
  end

  it 'reminds every participant 30 days before' do
    occasion = create(:occasion, group: circle, date: today + 30)

    expect { deliver }.to have_enqueued_mail(NotificationMailer, :occasion_reminder).twice
    expect(reminded).to contain_exactly(camille, marc)
    expect(Notification.first).to have_attributes(subject: occasion, data: { 'offset' => 30 })
  end

  it 'reminds again 7 days before' do
    create(:occasion, group: circle, date: today + 7)

    deliver

    expect(Notification.pluck(:data)).to all(eq('offset' => 7))
  end

  it 'reminds nobody on the other days' do
    create(:occasion, group: circle, date: today + 20)
    create(:occasion, group: circle, date: today + 31)
    create(:occasion, group: circle, date: today + 3)

    deliver

    expect(Notification.count).to eq(0)
  end

  it 'never reminds twice when the job runs again (idempotent)' do
    create(:occasion, group: circle, date: today + 30)

    deliver
    expect { deliver }.not_to have_enqueued_mail(NotificationMailer, :occasion_reminder)
    expect(Notification.count).to eq(2)
  end

  it 'catches up a reminder missed by a job that did not run' do
    create(:occasion, group: circle, date: today + 29)

    deliver
    expect(Notification.count).to eq(2)
    expect { described_class.deliver_due!(today: today + 1) }.not_to(change(Notification, :count))
  end

  it 'reminds again when the occasion moves to another date' do
    occasion = create(:occasion, group: circle, date: today + 7)
    deliver
    occasion.update!(date: today + 30)

    expect { deliver }.to change(Notification, :count).by(2)
  end

  it 'only reminds the selected participants' do
    occasion = create(:occasion, group: circle, date: today + 7)
    OccasionParticipant.create!(occasion: occasion, user: marc)

    deliver

    expect(reminded).to contain_exactly(marc)
  end

  it 'never reminds the celebrated person of their own birthday' do
    create(:occasion, group: circle, kind: 'birthday', title: nil, celebrated_user: marc, date: today + 7)

    deliver

    expect(reminded).to contain_exactly(camille)
  end

  it 'reminds the parent of a managed child, once' do
    lea = create(:managed_user, name: 'Léa', parent: camille)
    create(:membership, user: lea, group: circle)
    create(:occasion, group: circle, date: today + 7)

    deliver

    expect(reminded).to contain_exactly(camille, marc)
  end

  it 'respects the preference of each person' do
    marc.update!(notify_occasion_reminders: false)
    create(:occasion, group: circle, date: today + 30)

    deliver

    expect(reminded).to contain_exactly(camille)
  end

  it 'never reminds the celebrated parent through their managed child' do
    lea = create(:managed_user, name: 'Léa', parent: marc)
    create(:membership, user: lea, group: circle)
    create(:occasion, group: circle, kind: 'birthday', title: nil, celebrated_user: marc, date: today + 7)

    deliver

    expect(reminded).to contain_exactly(camille)
  end
end
