import { savePendingEmail } from "@/features/auth/lib/pendingEmailSession";
import { zodResolver } from "@hookform/resolvers/zod";
import { DotLottieReact } from "@lottiefiles/dotlottie-react";
import {
  AtSign,
  Eye,
  EyeOff,
  KeyRound,
  Loader2,
  User,
  UserCircle,
} from "lucide-react";
import { useState } from "react";
import { useForm } from "react-hook-form";
import { useNavigate } from "react-router-dom";
import { z } from "zod";
import { useAuthMessages } from "@/features/auth/hooks/useAuthMessages";
import { usePasswordStrength } from "@/features/auth/hooks/usePasswordStrength";
import { signUpSchema } from "@/features/auth/schemas/signUp.schema";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import { TermsModal } from "@/features/legal/components/TermsModal";
import { Button } from "@/shared/components/ui/button";
import { Card, CardContent } from "@/shared/components/ui/card";
import { Checkbox } from "@/shared/components/ui/checkbox";
import {
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
} from "@/shared/components/ui/form";
import { Input } from "@/shared/components/ui/input";
import { Progress } from "@/shared/components/ui/progress";

export function SignUp({
  setCurrentTab,
}: {
  setCurrentTab: (tab: string) => void;
}) {
  const form = useForm<z.infer<typeof signUpSchema>>({
    resolver: zodResolver(signUpSchema),
    defaultValues: {
      name: "",
      username: "",
      email: "",
      password: "",
      role: "athlete",
    },
  });
  const [showPassword, setShowPassword] = useState(false);
  const [isTermsModalOpen, setIsTermsModalOpen] = useState(false);
  // `required` has no effect on the Radix checkbox (it renders a button,
  // not an input), so acceptance was never actually enforced. The submit
  // button now waits for it, which is also what the mobile form does.
  const [acceptedTerms, setAcceptedTerms] = useState(false);
  const { signup, loading } = useAuthStore();
  const password = form.watch("password");
  const progress = usePasswordStrength(password);
  const navigate = useNavigate();

  async function onSubmit(values: z.infer<typeof signUpSchema>) {
    const result = await signup(values);
    if (result.success) {
      savePendingEmail("verify-email", values.email);
      navigate("/auth/verify-email", { state: { email: values.email } });
    }
  }

  useAuthMessages();

  return (
    <div className="flex flex-col space-y-2">
      <div className="flex justify-center">
        <DotLottieReact
          src="https://lottie.host/a06a613a-efd2-4dbd-96d0-2f4fd7344792/0jYYhWcj4H.lottie"
          loop
          autoplay
          className="m-0 w-50"
        />
      </div>

      <Card className="w-110 lg:120 xl:w-125">
        <CardContent>
          <div className="mb-3 text-center">
            <h2 className="text-2xl font-bold">Crie sua conta</h2>
            <p className="mt-1 text-sm text-muted-foreground">
              Preencha os dados abaixo para começar
            </p>
          </div>

          <div className="space-y-4">
            <Form {...form}>
              <form
                className="space-y-3"
                onSubmit={form.handleSubmit(onSubmit)}
              >
                <FormField
                  control={form.control}
                  name="name"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Nome</FormLabel>
                      <div className="relative">
                        <User
                          className="absolute top-2.5 left-3 h-4 w-4 text-muted-foreground"
                          aria-hidden="true"
                        />
                        <FormControl>
                          <Input
                            type="text"
                            placeholder="João da Silva"
                            className="pl-8"
                            {...field}
                          />
                        </FormControl>
                      </div>
                      <FormMessage className="text-xs" />
                    </FormItem>
                  )}
                />

                <FormField
                  control={form.control}
                  name="username"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Username</FormLabel>
                      <div className="relative">
                        <UserCircle
                          className="absolute top-2.5 left-3 h-4 w-4 text-muted-foreground"
                          aria-hidden="true"
                        />
                        <FormControl>
                          <Input
                            type="text"
                            placeholder="JoaoSilva"
                            className="pl-8"
                            {...field}
                          />
                        </FormControl>
                      </div>
                      <FormMessage className="text-xs" />
                    </FormItem>
                  )}
                />

                <FormField
                  control={form.control}
                  name="email"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Email</FormLabel>
                      <div className="relative">
                        <AtSign
                          className="absolute top-2.5 left-3 h-4 w-4 text-muted-foreground"
                          aria-hidden="true"
                        />
                        <FormControl>
                          <Input
                            type="email"
                            placeholder="joaosilva@provedor.com"
                            className="pl-8"
                            {...field}
                          />
                        </FormControl>
                      </div>
                      <FormMessage className="text-xs" />
                    </FormItem>
                  )}
                />

                <FormField
                  control={form.control}
                  name="password"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Senha</FormLabel>
                      <div className="relative">
                        <KeyRound
                          className="absolute top-2.5 left-3 h-4 w-4 text-muted-foreground"
                          aria-hidden="true"
                        />
                        <FormControl>
                          <Input
                            type={showPassword ? "text" : "password"}
                            placeholder="**********"
                            className="pl-8"
                            {...field}
                          />
                        </FormControl>
                        <button
                          type="button"
                          onClick={() => setShowPassword(!showPassword)}
                          aria-label={
                            showPassword ? "Ocultar senha" : "Mostrar senha"
                          }
                          aria-pressed={showPassword}
                          className="absolute top-2.5 right-3 transition-transform duration-300 ease-in-out"
                        >
                          {showPassword ? (
                            <EyeOff className="h-4 w-4 animate-pulse text-muted-foreground" />
                          ) : (
                            <Eye className="h-4 w-4 animate-pulse text-muted-foreground" />
                          )}
                        </button>
                      </div>
                      <FormMessage className="text-xs" />
                    </FormItem>
                  )}
                />

                <div className="flex flex-col space-y-3">
                  <div>
                    <Progress
                      value={progress}
                      aria-label="Segurança da senha"
                    />
                    <span className="text-xs">Segurança da senha</span>
                  </div>
                </div>

                <div className="flex flex-col space-y-2">
                  <div className="flex items-start space-x-2">
                    <Checkbox
                      id="terms"
                      checked={acceptedTerms}
                      onCheckedChange={(checked) =>
                        setAcceptedTerms(checked === true)
                      }
                    />
                    <div className="space-y-1">
                      <label
                        htmlFor="terms"
                        className="text-xs font-medium leading-none peer-disabled:cursor-not-allowed peer-disabled:opacity-70"
                      >
                        Aceito os termos para criar minha conta.
                      </label>
                      <button
                        type="button"
                        className="text-left text-xs font-medium underline underline-offset-4 hover:text-primary"
                        onClick={() => setIsTermsModalOpen(true)}
                      >
                        Ler termos e condições
                      </button>
                    </div>
                  </div>

                  <Button type="submit" disabled={loading || !acceptedTerms}>
                    {loading ? (
                      <>
                        <Loader2 className="animate-spin" aria-hidden="true" />
                        <span className="sr-only">Cadastrando...</span>
                      </>
                    ) : (
                      "Cadastrar"
                    )}
                  </Button>

                  <span className="text-xs">
                    Já se cadastrou?{" "}
                    <a
                      href="#"
                      className="underline decoration-solid"
                      onClick={() => setCurrentTab("login")}
                    >
                      Login
                    </a>
                  </span>
                </div>
              </form>
            </Form>
          </div>
        </CardContent>
      </Card>

      <TermsModal open={isTermsModalOpen} onOpenChange={setIsTermsModalOpen} />
    </div>
  );
}
