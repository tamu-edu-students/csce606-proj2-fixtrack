Rails.application.routes.draw do
  # Redirect to localhost from 127.0.0.1 to use same IP address with Vite
  constraints(host: "127.0.0.1") do
    get "(*path)", to: redirect { |params, req|
      "#{req.protocol}localhost:#{req.port}/#{params[:path]}"
    }
  end

  # Authentication
  devise_for :users, skip: [ :registrations ]

  # Root page
  root "home#index"
  get "home/index", to: "home#index"

  # Equipment management
  resources :equipment do
    get :photo, on: :member
    patch :lock, on: :member
    get :confirm_destroy, on: :member
    resources :preventive_maintenance_schedules, only: %i[index new create]
    resources :equipment_inspections, only: :create
  end

  # User management
  resources :users, only: %i[new create], path: "manage_users" do
    patch :role, on: :member, action: :update_role
  end

  get "/manage_users", to: "users#index", as: :manage_users

  # Maintenance tickets
  resources :maintenance_tickets,
            path: "issues",
            only: %i[index new create show] do
    patch :priority, on: :member,
                     to: "maintenance_tickets#update_priority"

    # Issue #22: Keep verification separate from the existing status workflow.
    patch :verify, on: :member,
                   to: "ticket_reviews#verify"

    patch :reopen, on: :member,
                   to: "ticket_reviews#reopen"

    patch :assignment, on: :member,
                       to: "maintenance_tickets#update_assignment"

    resources :repair_records,
              only: %i[create edit update destroy]
  end
  # Manager-specific functionality
  namespace :manager do
    resources :maintenance_tickets, only: :index
  end

  # Ticket status updates
  patch "maintenance_tickets/:id/status",
        to: "maintenance_tickets#update_status",
        as: :update_maintenance_ticket_status

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
end
