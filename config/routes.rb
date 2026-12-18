Rails.application.routes.draw do
  # Health check for docker compose and load balancers.
  get "up" => "rails/health#show", as: :rails_health_check

  # Captured emails (development only, ADR-0005)
  mount LetterOpenerWeb::Engine, at: "/letter_opener" if Rails.env.development?

  # Contract: docs/spec/openapi.yaml
  namespace :api do
    namespace :v1 do
      resources :books, param: :serial_number, only: %i[index show create destroy] do
        # FR-5: borrow / return
        resource :status, only: :update, controller: "book_statuses"
      end
      resources :readers, param: :card_number, only: %i[index show create]
    end
  end
end
