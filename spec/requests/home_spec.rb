# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Home", type: :request do
  describe "GET /" do
    context "when NEW_UI is disabled" do
      before { allow(NewUi).to receive(:enabled?).and_return(false) }

      it "returns the API welcome message" do
        get "/"

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("application/json")
        expect(response.parsed_body).to include("message" => "Welcome to Gifters API")
      end
    end

    context "when NEW_UI is enabled" do
      before { allow(NewUi).to receive(:enabled?).and_return(true) }

      it "renders an HTML page with the application layout and the Tailwind stylesheet" do
        get "/"

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/html")
        expect(response.body).to include("<!DOCTYPE html>")
        expect(response.body).to match(%r{<link[^>]+href="/assets/tailwind-[^"]+\.css"})
        expect(response.body).to include('<script type="importmap"')
      end
    end
  end
end
