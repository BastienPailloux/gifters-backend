module AuthHelpers
  def generate_jwt_token(user)
    # Real devise-jwt token, as issued by POST /api/v1/login.
    Warden::JWTAuth::UserEncoder.new.call(user, Api::V1::BaseController::JWT_SCOPE, nil).first
  end

  def auth_headers(user)
    {
      'Authorization' => "Bearer #{generate_jwt_token(user)}",
      'Accept' => 'application/json; test=true'
    }
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
